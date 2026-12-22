#include "DriftKeyVault.h"

#include <Kepler/turbomodule/Error.h>
#include <Kepler/turbomodule/Promise.h>
#include <apmf/process.h>
#include <apmf/iface/com/amazon/kepler/crypto/ICrypto.h>
#include <apmf/iface/com/amazon/kepler/crypto/ISymmetricAlgorithm.h>
#include <apmf/iface/com/amazon/kepler/keystore/BlockMode.h>
#include <apmf/iface/com/amazon/kepler/keystore/IKeystore.h>
#include <apmf/iface/com/amazon/kepler/keystore/SecurityLevel.h>
#include <stdexcept>
#include <thread>
#include <vector>

using apmf::iface::com::amazon::kepler::crypto::ICrypto;
using apmf::iface::com::amazon::kepler::crypto::ISymmetricAlgorithm;
using apmf::iface::com::amazon::kepler::keystore::BlockMode;
using apmf::iface::com::amazon::kepler::keystore::IKeystore;
using apmf::iface::com::amazon::kepler::keystore::SecurityLevel;
using com::amazon::kepler::turbomodule::Error;
using com::amazon::kepler::turbomodule::Promise;

namespace DriftKeyVaultTurboModule {
namespace {

constexpr const char* kKeyName = "drift.licensing.wrap.v1";
constexpr const char* kUnavailable =
    "Vega KeyVault is unavailable or is not reporting TEE protection.";

std::string base64Encode(const std::vector<uint8_t>& bytes) {
  static constexpr char kAlphabet[] =
      "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
  std::string output;
  for (size_t index = 0; index < bytes.size(); index += 3) {
    const uint32_t first = bytes[index];
    const uint32_t second = index + 1 < bytes.size() ? bytes[index + 1] : 0;
    const uint32_t third = index + 2 < bytes.size() ? bytes[index + 2] : 0;
    const uint32_t triple = (first << 16) | (second << 8) | third;
    output.push_back(kAlphabet[(triple >> 18) & 63]);
    output.push_back(kAlphabet[(triple >> 12) & 63]);
    output.push_back(index + 1 < bytes.size() ? kAlphabet[(triple >> 6) & 63] : '=');
    output.push_back(index + 2 < bytes.size() ? kAlphabet[triple & 63] : '=');
  }
  return output;
}

std::vector<uint8_t> base64Decode(const std::string& value) {
  auto decode = [](char character) -> int {
    if (character >= 'A' && character <= 'Z') return character - 'A';
    if (character >= 'a' && character <= 'z') return character - 'a' + 26;
    if (character >= '0' && character <= '9') return character - '0' + 52;
    if (character == '+') return 62;
    if (character == '/') return 63;
    return -1;
  };
  std::vector<uint8_t> bytes;
  int buffer = 0;
  int bits = 0;
  for (char character : value) {
    if (character == '=') break;
    const int decoded = decode(character);
    if (decoded < 0) continue;
    buffer = (buffer << 6) | decoded;
    bits += 6;
    if (bits >= 8) {
      bits -= 8;
      bytes.push_back(static_cast<uint8_t>((buffer >> bits) & 0xff));
    }
  }
  return bytes;
}

apmf::Ptr<IKeystore> loadKeystore() {
  auto const process = apmf::GetProcessObject();
  auto const component = process->getComponent("/com.amazon.kepler.keystore.keyvault");
  if (component == nullptr) throw std::runtime_error(kUnavailable);
  auto keystore = component.TryQueryInterface<IKeystore>();
  if (keystore == nullptr) throw std::runtime_error(kUnavailable);
  return keystore;
}

apmf::Ptr<ICrypto> loadCrypto() {
  auto const process = apmf::GetProcessObject();
  auto const component = process->getComponent("/com.amazon.kepler.crypto.keyvault");
  if (component == nullptr) throw std::runtime_error(kUnavailable);
  auto crypto = component.TryQueryInterface<ICrypto>();
  if (crypto == nullptr) throw std::runtime_error(kUnavailable);
  return crypto;
}

apmf::Ptr<apmf::iface::com::amazon::kepler::crypto::ISymmetricKey> loadOrCreateKey(
    apmf::Ptr<IKeystore> keystore) {
  try {
    return keystore->getKey(kKeyName);
  } catch (...) {
    auto builder = keystore->makeSymmetricKeyBuilder();
    builder->name(kKeyName);
    builder->exportable(false);
    builder->bits(256);
    builder->addBlockMode(BlockMode::GCM);
    return builder->buildGenerated();
  }
}

template <typename Work>
Promise runOnWorker(Work work) {
  return Promise([work](std::shared_ptr<Promise> promise) {
    std::thread([promise, work]() {
      try {
        promise->resolve(work());
      } catch (const std::exception& error) {
        promise->reject(Error(error.what()));
      } catch (...) {
        promise->reject(Error("The Vega KeyVault operation failed."));
      }
    }).detach();
  });
}

}  // namespace

DriftKeyVault::DriftKeyVault() = default;

void DriftKeyVault::ensureReady() {
  auto keystore = loadKeystore();
  auto level = keystore->getSecurityLevel();
  if (level == nullptr || level->value != SecurityLevel::SECURITY_LEVEL_TEE.value) {
    throw std::runtime_error(kUnavailable);
  }
  loadOrCreateKey(keystore);
}

std::string DriftKeyVault::readSecurityLevel() {
  auto keystore = loadKeystore();
  auto level = keystore->getSecurityLevel();
  if (level == nullptr) return "UNAVAILABLE";
  if (level->value == SecurityLevel::SECURITY_LEVEL_TEE.value) return "TEE";
  if (level->value == SecurityLevel::SECURITY_LEVEL_SOFTWARE.value) return "SOFTWARE";
  return "UNAVAILABLE";
}

std::string DriftKeyVault::encryptPayload(std::string plaintextBase64) {
  ensureReady();
  auto keystore = loadKeystore();
  auto crypto = loadCrypto();
  auto key = loadOrCreateKey(keystore);
  auto ivBytes = crypto->getRandom(12);
  auto builder = crypto->makeGcmCipherContextBuilder(
      crypto->getSymmetricAlgorithmByName(ISymmetricAlgorithm::AES256));
  builder->iv(ivBytes)->key(key);
  auto plaintext = base64Decode(plaintextBase64);
  auto ciphertext = builder->buildEncryptionContext()->encrypt(plaintext);
  return std::string("{\"iv\":\"") + base64Encode(std::vector<uint8_t>(ivBytes.begin(), ivBytes.end())) +
         "\",\"ciphertext\":\"" + base64Encode(std::vector<uint8_t>(ciphertext.begin(), ciphertext.end())) + "\"}";
}

std::string DriftKeyVault::decryptPayload(std::string ivBase64, std::string ciphertextBase64) {
  ensureReady();
  auto keystore = loadKeystore();
  auto crypto = loadCrypto();
  auto key = loadOrCreateKey(keystore);
  auto builder = crypto->makeGcmCipherContextBuilder(
      crypto->getSymmetricAlgorithmByName(ISymmetricAlgorithm::AES256));
  auto iv = base64Decode(ivBase64);
  builder->iv(iv)->key(key);
  auto plaintext = builder->buildDecryptionContext()->decrypt(base64Decode(ciphertextBase64));
  return base64Encode(std::vector<uint8_t>(plaintext.begin(), plaintext.end()));
}

void DriftKeyVault::deleteKey() {
  auto keystore = loadKeystore();
  try {
    auto key = keystore->getKey(kKeyName);
    keystore->removeKey(key);
  } catch (...) {
    // Missing keys are already deleted.
  }
}

Promise DriftKeyVault::getSecurityLevel() {
  return runOnWorker([this]() { return readSecurityLevel(); });
}

Promise DriftKeyVault::encrypt(std::string plaintextBase64) {
  return runOnWorker([this, plaintextBase64]() { return encryptPayload(plaintextBase64); });
}

Promise DriftKeyVault::decrypt(std::string ivBase64, std::string ciphertextBase64) {
  return runOnWorker([this, ivBase64, ciphertextBase64]() {
    return decryptPayload(ivBase64, ciphertextBase64);
  });
}

Promise DriftKeyVault::removeKey() {
  return runOnWorker([this]() {
    deleteKey();
    return std::string();
  });
}

}  // namespace DriftKeyVaultTurboModule
