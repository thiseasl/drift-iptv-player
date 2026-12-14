# LG webOS TV target foundation

This folder contains the initial webOS application metadata. The shared web-runtime client uses HTML video for browser-supported streams and handles the LG remote Back key (key code 461) by closing the player overlay.

## Stage the app

From `platforms/web-tv-app` run `npm run stage:webos`. This builds the shared web client and copies `dist/` plus `appinfo.json` into `platforms/webos/package/`. The staging folder is generated and is not committed.

## Still required

- Validate `appinfo.json` and package the app with the webOS TV SDK / CLI.
- Add an approved app icon and store assets.
- Validate HTML video format support and add webOS-specific media/lifecycle integration where required.
- Add remote-key registration, Back behavior, audio/subtitle handling, error recovery and device-specific format coverage.
- Create developer/signing credentials, build a signed `.ipk`, test on representative LG TVs and complete LG Seller Lounge review.

A successful static web build does not prove that the package or media playback works on a physical LG TV.
