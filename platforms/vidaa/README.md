# Hisense VIDAA

DRIFT ships a VIDAA TV app bundle staged from `platforms/web-tv-app`. The player starts only when the VIDAA runtime exposes Hisense device APIs such as `Hisense_GetModelName`. Desktop and phone browsers are refused.

VIDAA distributes store apps as TV-runtime applications. This repository stages an unsigned zip for partner submission. It is not a public website player.

## Stage the app

From `platforms/web-tv-app` run `npm run package:vidaa`. This writes `platforms/vidaa/package/` and `platforms/vidaa/dist-unsigned/DRIFT-vidaa.zip`.

## Still required

- VIDAA partner onboarding, sample hardware and store listing.
- Physical Hisense/VIDAA playback, remote Back and CORS validation.
- Production licensing configuration.

A successful static build does not prove playback on a physical VIDAA TV.
