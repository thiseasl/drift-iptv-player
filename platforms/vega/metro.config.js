const path = require("node:path");
const { getDefaultConfig, mergeConfig } = require("@react-native/metro-config");

const projectRoot = __dirname;
const sharedCoreRoot = path.resolve(projectRoot, "../web-tv-core");
const sharedJsRoot = path.resolve(projectRoot, "../shared-js");
const nativeSecureStorageRoot = path.resolve(projectRoot, "native-secure-storage");
const escape = (value) => value.replace(/[/\\^$.*+?()[\]{}|-]/g, "\\$&");
const below = (directory) => new RegExp(
  `^${escape(path.join(nativeSecureStorageRoot, directory))}[/\\\\].*`,
);
const defaultConfig = getDefaultConfig(projectRoot);

module.exports = mergeConfig(defaultConfig, {
  watchFolders: [sharedCoreRoot, sharedJsRoot],
  resolver: {
    nodeModulesPaths: [
      path.resolve(projectRoot, "node_modules"),
      path.resolve(projectRoot, "../../node_modules")
    ],
    blockList: [
      defaultConfig.resolver.blockList,
      // Native CMake build outputs contain SDK symlinks that Metro must not index.
      below("build"),
      // The app resolves the module's runtime dependencies from the app node_modules.
      below("node_modules")
    ]
  }
});
