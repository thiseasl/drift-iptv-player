#include <Kepler/turbomodule/KeplerTurboModuleRegistration.h>

#include "turbo-modules/DriftKeyVault.h"

extern "C" {
__attribute__((visibility("default"))) void autoLinkKeplerTurboModulesV1() noexcept {
  KEPLER_REGISTER_TURBO_MODULE(DriftKeyVaultTurboModule, DriftKeyVault);
}
}
