module.exports = {
  dependencies: {},
  kepler: {
    keplerInitializationSharedLibrary: "com.drift.iptvplayer.keyvault",
    autolink: {
      "com.drift.iptvplayer.keyvault": {
        libraryName: "libdrift-keyvault.so",
        provider: "application",
        linkDynamic: true,
        turbomodules: ["DriftKeyVault"],
      },
    },
  },
};
