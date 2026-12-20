# Titan OS

DRIFT ships a Titan OS TV app bundle staged from `platforms/web-tv-app`. The player starts only when the Titan runtime identifies itself and the Titan SDK returns device information. Desktop and phone browsers are refused.

Titan OS distributes store apps as TV-runtime applications. This repository stages an unsigned zip for partner submission. It is not a public website player.

## Stage the app

From `platforms/web-tv-app` run `npm run package:titan`. This writes `platforms/titan/package/` and `platforms/titan/dist-unsigned/DRIFT-titan.zip`.

## Still required

- Titan OS partner onboarding and QA.
- Physical-device playback, remote and CORS checks.
- Production licensing configuration.

A successful static build does not prove playback on a physical Titan OS TV.
