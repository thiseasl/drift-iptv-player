#include "DriftKeyVaultSpec.h"

using namespace com::amazon::kepler::turbomodule;

namespace DriftKeyVaultTurboModule {
DriftKeyVaultSpec::DriftKeyVaultSpec() : KeplerTurboModule("DriftKeyVault") {}
DriftKeyVaultSpec::~DriftKeyVaultSpec() = default;

void DriftKeyVaultSpec::aggregateMethods(MethodAggregator<KeplerTurboModule>& methodAggregator) const noexcept {
  methodAggregator.addMethod("getSecurityLevel", &DriftKeyVaultSpec::getSecurityLevel);
  methodAggregator.addMethod("encrypt", &DriftKeyVaultSpec::encrypt);
  methodAggregator.addMethod("decrypt", &DriftKeyVaultSpec::decrypt);
  methodAggregator.addMethod("removeKey", &DriftKeyVaultSpec::removeKey);
}
}
