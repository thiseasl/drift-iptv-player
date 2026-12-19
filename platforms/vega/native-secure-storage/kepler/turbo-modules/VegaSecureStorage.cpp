#include "VegaSecureStorage.h"

#include <apmf/apmf_base.h>
#include <apmf/process.h>
#include <apmf/ptr.h>
#include <apmf/iface/com/amazon/kepler/security/IKeplerSecurityModule.h>
#include <apmf/iface/com/amazon/kepler/keystore/BlockMode.h>
#include <apmf/iface/com/amazon/kepler/keystore/IKeystore.h>
#include <apmf/iface/com/amazon/kepler/keystore/IKeystoreKey.h>
#include <apmf/iface/com/amazon/kepler/keystore/IKeystoreModule.h>
#include <apmf/iface/com/amazon/kepler/keystore/IKeystoreSymmetricKeyBuilder.h>
#include <apmf/iface/com/amazon/kepler/keystore/SecurityLevel.h>
#include <apmf/iface/com/amazon/kepler/keystore/NoSuchKeyError.h>
#include <apmf/iface/com/amazon/kepler/crypto/ICrypto.h>
#include <apmf/iface/com/amazon/kepler/crypto/IEncryptionContext.h>
#include <apmf/iface/com/amazon/kepler/crypto/IDecryptionContext.h>
#include <apmf/iface/com/amazon/kepler/crypto/ISymmetricKey.h>
#include <apmf/iface/com/amazon/kepler/crypto/IGcmContextBuilder.h>

#include <cstdint>
#include <stdexcept>
#include <string>
#include <thread>
#include <vector>

using namespace com::amazon::kepler::turbomodule;
namespace kSecurity = apmf::iface::com::amazon::kepler::security;
namespace kKeystore = apmf::iface::com::amazon::kepler::keystore;
namespace kCrypto = apmf::iface::com::amazon::kepler::crypto;

namespace VegaSecureStorageTurboModule {
namespace {

constexpr const char* kKeyName = "drift.licensing.session.aes256gcm.v1";
constexpr const char* kAadText = "DRIFT|licensing-session|v1";
constexpr size_t kIvBytes = 12;
constexpr size_t kTagBytes = 16;
constexpr size_t kMaximumPlaintextBytes = 64 * 1024;
constexpr size_t kMaximumEnvelopeBytes = 128 * 1024;

struct NativeContext {
  apmf::Ptr<kKeystore::IKeystore> keystore;
  apmf::Ptr<kCrypto::ICrypto> crypto;
  apmf::Ptr<kCrypto::ISymmetricKey> key;
  kKeystore::SecurityLevel securityLevel{};
};

std::vector<uint8_t> asBytes(const std::string& value) {
  return std::vector<uint8_t>(value.begin(), value.end());
}

std::string toHex(const std::vector<uint8_t>& bytes) {
  static constexpr char digits[] = "0123456789abcdef";
  std::string result;
  result.reserve(bytes.size() * 2);
  for (const auto byte : bytes) {
    result.push_back(digits[(byte >> 4) & 0x0f]);
    result.push_back(digits[byte & 0x0f]);
  }
  return result;
}

uint8_t fromHexDigit(char value) {
  if (value >= '0' && value <= '9') return static_cast<uint8_t>(value - '0');
  if (value >= 'a' && value <= 'f') return static_cast<uint8_t>(value - 'a' + 10);
  if (value >= 'A' && value <= 'F') return static_cast<uint8_t>(value - 'A' + 10);
  throw std::runtime_error("The saved secure-storage envelope is malformed.");
}

std::vector<uint8_t> fromHex(const std::string& value) {
  if (value.size() % 2 != 0) throw std::runtime_error("The saved secure-storage envelope is malformed.");
  std::vector<uint8_t> result;
  result.reserve(value.size() / 2);
  for (size_t i = 0; i < value.size(); i += 2) {
    result.push_back(static_cast<uint8_t>((fromHexDigit(value[i]) << 4) | fromHexDigit(value[i + 1])));
  }
  return result;
}

NativeContext openContext() {
  auto process = apmf::GetProcessObject();

  auto securityModule = process->getComponent("/com.amazon.kepler.security")
      .TryQueryInterface<kSecurity::IKeplerSecurityModule>();
  if (!securityModule) throw std::runtime_error("Vega security service is unavailable.");

  auto credential = securityModule->getCurrentContextCredential();
  if (!credential) throw std::runtime_error("Vega did not provide the app security credential.");

  auto keystoreModule = process->getComponent("/com.amazon.kepler.keystore")
      .TryQueryInterface<kKeystore::IKeystoreModule>();
  if (!keystoreModule) throw std::runtime_error("Vega keystore service is unavailable.");

  auto keystore = keystoreModule->getMostSecurePrivateKeystore(credential);
  if (!keystore) throw std::runtime_error("Vega did not provide an app-private keystore.");

  const auto securityLevel = keystore->getSecurityLevel();
  if (securityLevel.value != kKeystore::SecurityLevel::SECURITY_LEVEL_TEE.value) {
    throw std::runtime_error("DRIFT requires a TEE-backed Vega keystore; software storage is not accepted.");
  }

  auto crypto = process->getComponent("/com.amazon.kepler.crypto")
      .TryQueryInterface<kCrypto::ICrypto>();
  if (!crypto) throw std::runtime_error("Vega cryptography service is unavailable.");

  apmf::Ptr<kCrypto::ISymmetricKey> key;
  try {
    auto savedKey = keystore->getKey(kKeyName);
    key = savedKey.TryQueryInterface<kCrypto::ISymmetricKey>();
    if (!key) throw std::runtime_error("The saved DRIFT keystore key has an unsupported type.");
  } catch (const kKeystore::NoSuchKeyError&) {
    auto builder = keystore->makeSymmetricKeyBuilder();
    const std::vector<std::string> purposes{"ENCRYPT", "DECRYPT"};
    builder->name(kKeyName);
    builder->addBlockMode(kKeystore::BlockMode::GCM);
    builder->purposes(purposes);
    builder->exportable(false);
    builder->bits(256);
    key = builder->buildGenerated();
    if (!key) throw std::runtime_error("Vega failed to create the DRIFT keystore key.");
  }

  return NativeContext{keystore, crypto, key, securityLevel};
}

std::string securityLevelName(const kKeystore::SecurityLevel& level) {
  if (level.value == kKeystore::SecurityLevel::SECURITY_LEVEL_TEE.value) return "TEE";
  if (level.value == kKeystore::SecurityLevel::SECURITY_LEVEL_SOFTWARE.value) return "SOFTWARE";
  return "UNKNOWN";
}

std::string encryptValue(const std::string& plaintext) {
  if (plaintext.size() > kMaximumPlaintextBytes) {
    throw std::runtime_error("The licensing session exceeds the secure-storage size limit.");
  }

  auto context = openContext();
  auto iv = context.crypto->getRandom(static_cast<int32_t>(kIvBytes));
  if (iv.size() != kIvBytes) throw std::runtime_error("Vega returned an invalid AES-GCM nonce.");

  auto algorithm = context.crypto->getSymmetricAlgorithmByName("AES256");
  auto builder = context.crypto->makeGcmCipherContextBuilder(algorithm);
  const auto aad = asBytes(kAadText);
  builder->key(context.key);
  builder->iv(iv);
  builder->tagLength(static_cast<int32_t>(kTagBytes));
  builder->additionalData(aad);

  auto encrypted = builder->buildEncryptionContext()->encrypt(asBytes(plaintext));
  if (encrypted.size() < kTagBytes) throw std::runtime_error("Vega returned an invalid AES-GCM ciphertext.");
  return "v1:" + toHex(iv) + ":" + toHex(encrypted);
}

std::string decryptValue(const std::string& envelope) {
  if (envelope.size() > kMaximumEnvelopeBytes) {
    throw std::runtime_error("The saved secure-storage envelope exceeds the size limit.");
  }
  const auto first = envelope.find(':');
  const auto second = first == std::string::npos ? std::string::npos : envelope.find(':', first + 1);
  if (first == std::string::npos || second == std::string::npos ||
      envelope.substr(0, first) != "v1" || envelope.find(':', second + 1) != std::string::npos) {
    throw std::runtime_error("The saved secure-storage envelope is malformed or unsupported.");
  }

  const auto iv = fromHex(envelope.substr(first + 1, second - first - 1));
  const auto encrypted = fromHex(envelope.substr(second + 1));
  if (iv.size() != kIvBytes || encrypted.size() < kTagBytes) {
    throw std::runtime_error("The saved secure-storage envelope is incomplete.");
  }

  auto context = openContext();
  auto algorithm = context.crypto->getSymmetricAlgorithmByName("AES256");
  auto builder = context.crypto->makeGcmCipherContextBuilder(algorithm);
  const auto aad = asBytes(kAadText);
  builder->key(context.key);
  builder->iv(iv);
  builder->tagLength(static_cast<int32_t>(kTagBytes));
  builder->additionalData(aad);

  const auto plaintext = builder->buildDecryptionContext()->decrypt(encrypted);
  if (plaintext.size() > kMaximumPlaintextBytes) {
    throw std::runtime_error("The decrypted licensing session exceeds the size limit.");
  }
  return std::string(plaintext.begin(), plaintext.end());
}

template <typename Work>
Promise runOnWorker(const std::shared_ptr<std::mutex>& mutex, Work work) {
  return Promise([mutex, work](std::shared_ptr<Promise> promise) {
    std::thread([mutex, work, promise]() {
      try {
        std::lock_guard<std::mutex> lock(*mutex);
        promise->resolve(work());
      } catch (const std::exception& error) {
        promise->reject(Error(error.what()));
      } catch (...) {
        promise->reject(Error("The Vega secure-storage operation failed."));
      }
    }).detach();
  });
}

} // namespace

VegaSecureStorage::VegaSecureStorage() : mutex_(std::make_shared<std::mutex>()) {}

Promise VegaSecureStorage::initialize() {
  return runOnWorker(mutex_, []() {
    const auto context = openContext();
    return securityLevelName(context.securityLevel);
  });
}

Promise VegaSecureStorage::encrypt(std::string plaintext) {
  return runOnWorker(mutex_, [plaintext = std::move(plaintext)]() {
    return encryptValue(plaintext);
  });
}

Promise VegaSecureStorage::decrypt(std::string envelope) {
  return runOnWorker(mutex_, [envelope = std::move(envelope)]() {
    return decryptValue(envelope);
  });
}

} // namespace VegaSecureStorageTurboModule
