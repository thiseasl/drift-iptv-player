#pragma once

#include "generated/DriftKeyVaultSpec.h"
#include <string>

namespace DriftKeyVaultTurboModule {

class DriftKeyVault final : public DriftKeyVaultSpec {
 public:
  DriftKeyVault();
  ~DriftKeyVault() noexcept override = default;

  com::amazon::kepler::turbomodule::Promise getSecurityLevel() override;
  com::amazon::kepler::turbomodule::Promise encrypt(std::string plaintextBase64) override;
  com::amazon::kepler::turbomodule::Promise decrypt(std::string ivBase64, std::string ciphertextBase64) override;
  com::amazon::kepler::turbomodule::Promise removeKey() override;

 private:
  void ensureReady();
  std::string readSecurityLevel();
  std::string encryptPayload(std::string plaintextBase64);
  std::string decryptPayload(std::string ivBase64, std::string ciphertextBase64);
  void deleteKey();
};

}  // namespace DriftKeyVaultTurboModule
