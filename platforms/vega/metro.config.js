const path = require("node:path");
const { getDefaultConfig, mergeConfig } = require("@react-native/metro-config");

const projectRoot = __dirname;
const sharedCoreRoot = path.resolve(projectRoot, "../web-tv-core");

module.exports = mergeConfig(getDefaultConfig(projectRoot), {
  watchFolders: [sharedCoreRoot],
  resolver: {
    nodeModulesPaths: [
      path.resolve(projectRoot, "node_modules"),
      path.resolve(projectRoot, "../../node_modules")
    ]
  }
});
