# LG webOS TV target foundation

This folder contains the webOS application metadata. The packaged client uses a dedicated webOS HTML-video adapter when `webOSSystem` or `PalmSystem` is present, and refuses to run as a normal browser page. The adapter sets inline playback, maps LG media errors, pauses on app close/relaunch, and still handles the LG remote Back key (key code 461).

## Stage the app

From `platforms/web-tv-app` run `npm run stage:webos`. This builds the shared web client and copies `dist/` plus `appinfo.json` into `platforms/webos/package/`. `npm run package:webos` also writes an unsigned `.ipk` archive. Signing still requires LG developer credentials. The staging and unsigned output folders are generated and are not committed.

## Still required

- Validate `appinfo.json` and package the app with the webOS TV SDK / CLI.
- Add an approved app icon and store assets.
- Validate HTML video format support and add webOS-specific media/lifecycle integration where required.
- Add remote-key registration, Back behavior, audio/subtitle handling, error recovery and device-specific format coverage.
- Create developer/signing credentials, build a signed `.ipk`, test on representative LG TVs and complete LG Seller Lounge review.

A successful static web build does not prove that the package or media playback works on a physical LG TV.
