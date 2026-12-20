#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
npx keplerscript-turbomodule-api codegen src/turbo-modules/NativeDriftKeyVault.ts \
  -o kepler/turbo-modules/ \
  --new \
  --namespace DriftKeyVaultTurboModule
