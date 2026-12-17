# DRIFT IPTV PLAYER

A branded IPTV player with native and browser-runtime clients across TV, mobile and desktop platforms. The established Android TV client is built in Kotlin with Jetpack Compose and Media3/ExoPlayer; the browser TV client uses TypeScript and platform-specific packaging/adapters.

The project includes Android TV and mobile, iPhone/iPad, Apple TV, macOS, Windows, Roku, Fire TV Vega OS, Samsung Tizen, LG webOS, Hisense VIDAA, Whale TV and Titan OS targets. See the [platform readiness matrix](docs/platform-readiness.md) for implementation status and release gates.

VIDAA, Whale TV and Titan OS now have hosted HTML5 deployment targets that reuse the shared browser TV app. These are not native binaries or signed store packages; vendor partner onboarding and physical-device validation remain required.

> **Disclaimers.** DRIFT is an independent media player. It ships no channels, streams or credentials. You are responsible for the legality of the sources you connect to it. Piracy is not supported.

## Browser TV build and staging

From `platforms/web-tv-app`:

```sh
npm ci
npm run build
npm run stage:tv
```

The individual targets can be staged with `npm run stage:tizen`, `stage:webos`, `stage:vidaa`, `stage:whale` or `stage:titan`. The resulting `platforms/<target>/package/` directories are generated deployment bundles. Tizen/webOS include their vendor metadata; VIDAA/Whale/Titan include deployment descriptors for hosted HTML5 delivery.

A successful web build does not establish device compatibility, signed packaging, store certification or production readiness. See each platform README and [platform readiness](docs/platform-readiness.md).

## Project structure

```text
platforms/
  android/ ios/ tvos/ macos/ windows/
  roku/ vega/ tizen/ webos/ vidaa/ whale/ titan/
  web-tv-app/ web-tv-core/
shared-core/
```

The Gradle root, shared Kotlin module and Supabase backend remain at repository root as shared infrastructure.
