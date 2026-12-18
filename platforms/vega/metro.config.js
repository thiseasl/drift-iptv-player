const path = require("node:path");
const { getDefaultConfig, mergeConfig } = require("@react-native/metro-config");

const projectRoot = __dirname;
const sharedCoreRoot = path.resolve(projectRoot, "../web-tv-core");
const sharedJsRoot = path.resolve(projectRoot, "../shared-js");

module.exports = mergeConfig(getDefaultConfig(projectRoot), {
  watchFolders: [sharedCoreRoot, sharedJsRoot],
  resolver: {
    nodeModulesPaths: [
      path.resolve(projectRoot, "node_modules"),
      path.resolve(projectRoot, "../../node_modules")
    ]
  }
});
