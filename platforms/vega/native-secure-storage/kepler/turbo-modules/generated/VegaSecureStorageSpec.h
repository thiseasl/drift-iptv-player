#pragma once

#include <Kepler/turbomodule/ArrayBuffer.h>
#include <Kepler/turbomodule/Callback.h>
#include <Kepler/turbomodule/Error.h>
#include <Kepler/turbomodule/HostCallback.h>
#include <Kepler/turbomodule/JSValue.h>
#include <Kepler/turbomodule/KeplerTurboModule.h>
#include <Kepler/turbomodule/NativeObject.h>
#include <Kepler/turbomodule/Promise.h>
#include <Kepler/turbomodule/TMLog.h>
#include <string>
#include <vector>

namespace VegaSecureStorageTurboModule {
class VegaSecureStorageSpec : public com::amazon::kepler::turbomodule::KeplerTurboModule {
protected:
  VegaSecureStorageSpec();
  virtual ~VegaSecureStorageSpec() = 0;
public:
  void aggregateMethods(com::amazon::kepler::turbomodule::MethodAggregator<com::amazon::kepler::turbomodule::KeplerTurboModule>& methodAggregator) const noexcept override;
  virtual com::amazon::kepler::turbomodule::Promise initialize() = 0;
  virtual com::amazon::kepler::turbomodule::Promise encrypt(std::string plaintext) = 0;
  virtual com::amazon::kepler::turbomodule::Promise decrypt(std::string envelope) = 0;
};
}
