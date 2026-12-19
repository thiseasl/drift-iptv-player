#include "VegaSecureStorageSpec.h"

using namespace com::amazon::kepler::turbomodule;

namespace VegaSecureStorageTurboModule {
VegaSecureStorageSpec::VegaSecureStorageSpec() : KeplerTurboModule("VegaSecureStorage") {}
VegaSecureStorageSpec::~VegaSecureStorageSpec() = default;

void VegaSecureStorageSpec::aggregateMethods(MethodAggregator<KeplerTurboModule>& methodAggregator) const noexcept {
  methodAggregator.addMethod("initialize", &VegaSecureStorageSpec::initialize);
  methodAggregator.addMethod("encrypt", &VegaSecureStorageSpec::encrypt);
  methodAggregator.addMethod("decrypt", &VegaSecureStorageSpec::decrypt);
}
}
