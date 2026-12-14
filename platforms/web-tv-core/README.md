# DRIFT Web TV Core

A platform-neutral TypeScript domain package for DRIFT clients that run in web-oriented TV runtimes.

## Included

- Extended M3U/M3U8 parsing with stable IDs compatible with the Android/Kotlin parser.
- Xtream category-prefix filtering.
- Safe Xtream API and stream URL construction with strict HTTP(S) base validation and encoded path/query values.
- Node-based conformance tests.

## Intended consumers

This package is a candidate shared domain layer for separate web-runtime clients such as Samsung Tizen, LG webOS, VIDAA, Whale TV and Titan OS. It is not a universal TV application. Each platform still needs its own packaging, remote/focus navigation, media engine integration, storage, lifecycle handling, device testing and certification.

Roku, Android/Fire TV, Fire TV Vega and native iOS do not consume this web package as their application runtime. Native Android/iOS continue to use their platform clients and the Kotlin shared core where supported.

## Development

```sh
npm install
npm test
```

No platform application or store package is included in this package yet.
