# DRIFT Software Architecture

**Status:** Architecture baseline and incremental refactoring guide.

## 1. Goals and non-negotiable rules

DRIFT is one multi-platform product, not one universal application. Native clients own their OS lifecycle, UI, accessibility, input, media engine, secure storage and packaging. Shared modules own portable product rules. Share policy and behavioural contracts, not platform mechanics.

1. Domain code must not depend on Compose, SwiftUI, AVPlayer, Media3, WebView2, Roku SceneGraph, Supabase or vendor SDKs.
2. UI code must not parse playlists, construct provider URLs, write credentials or issue raw database queries.
3. Provider, persistence, playback and entitlement integrations sit behind small interfaces/ports.
4. A platform feature is supported only when its adapter and tests prove it; browser fallback is not native AVPlay/Media3 playback parity.
5. Deliver vertical slices: data, UI, persistence/security, errors, automated tests and platform validation.
6. Do not combine a repository-wide directory move with feature delivery. Refactor incrementally and preserve database migrations and APIs.

## 2. Repository map

```text
/
├── platforms/
│   ├── android/          # Android TV + phone/tablet Gradle application/flavours
│   ├── ios/              # Native SwiftUI / AVPlayer iOS and iPadOS
│   ├── macos/            # Native SwiftUI / AVKit macOS
│   ├── tvos/             # Dedicated Apple TV SwiftUI client
│   ├── windows/          # WinUI 3 + WebView2 host
│   ├── roku/             # BrightScript / SceneGraph
│   ├── vega/             # React Native / Fire TV Vega
│   ├── web-tv-app/       # Packaged Tizen/webOS/VIDAA/Whale/Titan runtime and Windows shell bundle
│   ├── web-tv-core/      # TypeScript TV domain/runtime services
│   ├── tizen/            # Samsung packaged-app metadata
│   ├── webos/            # LG packaged-app metadata
│   ├── vidaa/            # Hisense VIDAA TV-runtime bundle
│   ├── whale/            # Whale TV TV-runtime bundle
│   └── titan/            # Titan OS TV-runtime bundle
├── shared-core/          # Kotlin Multiplatform portable policies/domain
├── platforms/shared-apple/# Swift services shared by Apple clients
├── platforms/shared-js/  # Shared TypeScript browser/runtime utilities
├── supabase/             # Account, device and entitlement backend
├── docs/                 # Product, architecture, readiness and release decisions
├── .github/workflows/    # Independent platform CI/release workflows
├── build.gradle.kts      # Root Gradle plugin declarations
└── settings.gradle.kts   # Gradle project composition
```

Android is intentionally a Gradle application rooted at `platforms/android` and included as `:app`. Keep root Gradle settings/build files at repository root. Each non-Android platform remains independently buildable from its own project manifest and workflow. Packaged Tizen and webOS adapters live under `platforms/web-tv-app/`. That bundle must not run as a browser player. Do not infer native implementation or certification from the presence of a vendor directory.

## 3. Dependency direction

```text
Platform UI / navigation
        |
Platform application services / view models
        |
Domain use cases + product policies  <--- shared-core where portable
        |
Ports: SourceRepository, CredentialStore, CatalogueStore,
       EpgRepository, PlaybackController, EntitlementProvider
        |
Platform adapters: HTTP, Room, Keychain, Credential Manager,
                   AVPlayer, Media3, AVPlay, HTMLMediaElement,
                   Roku video, Vega native modules
```

Dependencies point inward. Domain rules consume abstractions; platform adapters implement them. UI observes application state and invokes use cases. Native media APIs remain native behind a playback-controller boundary.

## 4. Domain ownership

| Domain | Owns | Excludes |
|---|---|---|
| `source` | M3U/Xtream models, validation, refresh, import limits, provider errors | UI and secret-store implementation |
| `catalogue` | Live/movie/series/season/episode models, categories, search | Decoder mechanics |
| `guide` | XMLTV parsing, channel mapping, programme windows, Now/Next | Vendor guide UI |
| `playback` | Playback state, retry/backoff, resume rules, track/aspect intent | Concrete player engine |
| `library` | Favourites, history, progress, Continue Watching, recent searches | Database implementation |
| `profile` | Profile identity, parental policy, profile-scoped rules | PIN UI and biometric APIs |
| `metadata` | Optional TMDB enrichment/matching | Required source behaviour |
| `entitlement` | Product feature policy and entitlement state | Store receipt secrets |
| `platform` | Lifecycle, input, secure storage, media capabilities, packaging | Duplicate product rules |

## 5. Shared-core policy

`shared-core/` is the canonical Kotlin Multiplatform home for portable Kotlin domain code. Grow it deliberately:

1. Stable domain models and identifiers (source, channel, programme, profile, progress).
2. Pure M3U/Xtream URL and parsing policies with common fixtures.
3. XMLTV parsing/matching and time-window policies.
4. Catalogue filtering, search normalization and content grouping.
5. Playback retry/recovery/resume policies.
6. Profile/library use-case contracts and portable entitlement policy.

Do not force Swift, TypeScript, BrightScript or C# consumers to call Kotlin. Keep language-native adapters where interop is inappropriate, and share conformance fixtures plus written behavioural contracts to prevent divergence. `platforms/web-tv-core/` is the browser-TV runtime core, not a second Android shared module.

## 6. Platform ownership

- **Android:** `platforms/android` owns TV/mobile flavours, Compose UI, Media3, Room, WorkManager and Android secure storage. TV and touch navigation remain distinct while repositories and policies are shared.
- **Apple:** `platforms/ios`, `platforms/macos` and `platforms/tvos` own native SwiftUI clients; reusable Swift services live in `platforms/shared-apple/`. Extract Swift-only Apple code when at least two Apple targets genuinely share it; secrets use Keychain.
- **Packaged TV apps:** `web-tv-app` owns the Tizen/webOS/Windows-shell UI; `web-tv-core` owns provider parsing, XMLTV, catalogues and shared policies. The player must refuse to run in a normal browser. Vendor folders contain packaging/config unless a dedicated adapter is required.
- **Windows:** `platforms/windows` owns WinUI, WebView2 host security and narrow typed native bridges. Never expose arbitrary native method invocation to web content.
- **Roku:** `platforms/roku` owns SceneGraph, tasks, registry persistence and Roku playback integration.
- **Vega:** `platforms/vega` owns React Native navigation and Vega native media/runtime integration.
- **Backend:** `supabase` owns account/device/entitlement functions and migrations. IPTV credentials and stream traffic remain client-side; never proxy or store provider passwords in the product backend.

## 7. Security boundaries

- Store credentials only in OS secure storage (Android Keystore-backed storage, Apple Keychain, Windows Credential Manager, or reviewed platform equivalent). Persist non-secret source metadata separately and reference secrets by opaque source/account key.
- Never put credentials in logs, analytics, crash breadcrumbs, screenshots, clipboard content, deep links or test fixtures.
- Validate native bridge origin, message schema, operation allow-list and payload size. Never expose generic filesystem, process, shell or credential APIs to WebView content.
- Bound playlist/XMLTV/API response sizes, set timeouts, validate URL schemes and prevent credential leakage across redirects.
- Keep optional analytics, metadata, billing and account services isolated from core playback. Core playback must work without a DRIFT sign-in.

## 8. Testing and release evidence

Each domain policy needs deterministic unit tests and shared fixture cases. Each platform adapter needs adapter/contract tests. Each CI workflow should type-check/compile, run unit tests, build or stage its distributable, run UI smoke tests where supported and retain artifacts where useful.

CI proves only what its workflow executes. Physical devices, real provider variations, codec/licensing behaviour, vendor SDK certification, signing and store approval remain explicit release gates in [Platform Readiness](platform-readiness.md).

## 9. Incremental restructuring sequence

1. Keep platform ownership and dependency rules aligned to this document.
2. Move pure policies from platform packages into `shared-core` only when multiple consumers can use them without platform dependencies.
3. Add conformance fixtures for M3U, Xtream URLs, XMLTV, search, retry and progress.
4. Extract platform data adapters from UI/view models; use constructor injection and test fakes.
5. Split UI and data modules only when build/test workflows can enforce the boundary.
6. Add CI dependency checks preventing shared code from importing UI/native frameworks.
7. Consider further Gradle modules or an Apple shared package only after the boundaries are proven.

## 10. Definition of done

A folder, screen or compile-only stub is not a completed feature. Completion requires acceptance criteria on the named platform, automated tests, actionable errors, protected secrets, accessibility/input coverage, updated documentation/readiness and explicit recording of any remaining device or store gates.
