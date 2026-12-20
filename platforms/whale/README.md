# Whale TV

DRIFT ships a Whale TV app bundle staged from `platforms/web-tv-app`. The player starts only when the Whale runtime identifies itself and the official DeviceInfo API returns a real device record. Desktop and phone browsers are refused.

Whale TV distributes store apps as TV-runtime applications. This repository stages an unsigned zip for partner submission. It is not a public website player.

## Stage the app

From `platforms/web-tv-app` run `npm run package:whale`. This writes `platforms/whale/package/` and `platforms/whale/dist-unsigned/DRIFT-whale.zip`.

## Still required

- Whale TV partner portal submission and model validation.
- Physical-device playback, remote and CORS checks.
- Production licensing configuration.

A successful static build does not prove playback on a physical Whale TV.
