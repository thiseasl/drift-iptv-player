#pragma once

#include "generated/VegaSecureStorageSpec.h"
#include <memory>
#include <mutex>

namespace VegaSecureStorageTurboModule {
class VegaSecureStorage final : public VegaSecureStorageSpec {
public:
  VegaSecureStorage();
  ~VegaSecureStorage() noexcept override = default;
  com::amazon::kepler::turbomodule::Promise initialize() override;
  com::amazon::kepler::turbomodule::Promise encrypt(std::string plaintext) override;
  com::amazon::kepler::turbomodule::Promise decrypt(std::string envelope) override;
private:
  std::shared_ptr<std::mutex> mutex_;
};
}
