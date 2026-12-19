cmake_minimum_required(VERSION 3.22)
project(VegaSecureStorage VERSION 1.0 LANGUAGES CXX C)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

if(CMAKE_CXX_COMPILER_ID MATCHES "Clang")
  add_link_options("LINKER:--no-undefined" "LINKER:-z,defs")
endif()

set(HEADERS
  kepler/turbo-modules/generated/VegaSecureStorageSpec.h
  kepler/turbo-modules/VegaSecureStorage.h
)
set(SOURCES
  kepler/turbo-modules/generated/VegaSecureStorageSpec.cpp
  kepler/turbo-modules/VegaSecureStorage.cpp
  kepler/AutoLinkInit.cpp
)

find_package(Apmf REQUIRED)
find_package(Kepler REQUIRED)
find_package(turbomoduleAPI CONFIG REQUIRED)

kepler_add_idl_import_library(
  idl_pkg
  PACKAGES
    com.amazon.kepler.security
    com.amazon.kepler.keystore
    com.amazon.kepler.crypto
)

kepler_add_turbo_module_library(VegaSecureStorage SHARED ${HEADERS} ${SOURCES})
target_link_libraries(VegaSecureStorage PRIVATE idl_pkg)
install(TARGETS VegaSecureStorage)
