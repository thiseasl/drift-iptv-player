module.exports = {
  dependency: {
    platforms: {
      kepler: {
        autolink: {
          VegaSecureStorage: {
            libraryName: "libVegaSecureStorage.so",
            linkDynamic: true,
            provider: "application",
            components: [],
            turbomodules: ["VegaSecureStorage"]
          }
        }
      }
    }
  }
};
