cmake_minimum_required(VERSION 3.19)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
project(drift-keyvault VERSION 1.0 LANGUAGES CXX C)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

set(HEADERS
  kepler/turbo-modules/generated/DriftKeyVaultSpec.h
  kepler/turbo-modules/DriftKeyVault.h
)
set(SOURCES
  kepler/turbo-modules/generated/DriftKeyVaultSpec.cpp
  kepler/turbo-modules/DriftKeyVault.cpp
  kepler/AutoLinkInit.cpp
)

find_package(turbomoduleAPI CONFIG REQUIRED)
kepler_add_turbo_module_library(drift-keyvault ${HEADERS} ${SOURCES})

find_package(Apmf REQUIRED)
find_package(Vega REQUIRED)
kepler_add_idl_import_library(
  drift_keyvault_idl
  PACKAGES
  com.amazon.kepler.keystore
  com.amazon.kepler.crypto
)
target_link_libraries(drift-keyvault PRIVATE drift_keyvault_idl)
install(TARGETS drift-keyvault)
