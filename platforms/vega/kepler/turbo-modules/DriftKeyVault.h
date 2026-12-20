#pragma once

#include <Kepler/turbomodule/KeplerTurboModule.h>
#include <apmf/apmf_base.h>
#include <apmf/ptr.h>
#include <string>

namespace DriftKeyVaultTurboModule {

class DriftKeyVault : public com::amazon::kepler::turbomodule::KeplerTurboModule {
 public:
  DriftKeyVault();

  std::string getSecurityLevel();
  std::string encrypt(std::string plaintextBase64);
  std::string decrypt(std::string ivBase64, std::string ciphertextBase64);
  void removeKey();

 private:
  void ensureReady();
};

}  // namespace DriftKeyVaultTurboModule
