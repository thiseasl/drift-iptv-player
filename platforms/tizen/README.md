# Samsung Tizen TV target foundation

This folder contains the Tizen TV widget manifest. The packaged client uses Samsung's AVPlay product API and refuses to run as a normal browser page.

## Current state

- Tizen widget manifest with internet and TV input/audio privileges.
- AVPlay adapter using `open`, `setDisplayRect`, `setListener`, `prepareAsync`, `play`, `stop` and `close`.
- AVPlay display coordinates are scaled to Samsung's fixed 1920×1080 coordinate space.
- The static client is built from `platforms/web-tv-app`.

## Stage the app

From `platforms/web-tv-app` run `npm run stage:tizen`. This builds the shared web client and copies `dist/` plus this manifest into `platforms/tizen/package/`. `npm run package:tizen` also writes an unsigned `DRIFT.wgt` archive. Signing still requires a Samsung certificate profile. The staging and unsigned output folders are generated and are not committed.

## Still required

- Build the web client and stage its `dist/` output beside `config.xml`.
- Validate the widget manifest and privileges with the target Tizen TV SDK.
- Add remote-key registration, focus/Back behavior validation, audio/subtitle track controls, buffering/recovery UI and device-specific format handling.
- Create a Samsung certificate profile, sign a `.wgt`, test on representative physical TVs and complete Samsung Seller Office review.

A successful web bundle build does not prove that the AVPlay adapter or package works on a physical Samsung TV.
