# DRIFT — Repository Audit & Architecture Proposal

**Audit date:** 14 December 2026  
**Repository:** `thiseasl/drift-iptv-player`  
**Branch reviewed:** `main`  
**Purpose:** Baseline audit against `MASTER_DEVELOPMENT_STRATEGY.md`

> This is a repository-based assessment, not a claim that every line has been exhaustively code-reviewed or that every target device has been tested. Findings below distinguish repository evidence from recommendations and items that still require verification.

---

## 1. Executive summary

DRIFT currently has a substantial native Android TV application. It is not yet a cross-platform application suite.

The current implementation is built around Kotlin, Android/Jetpack Compose for TV, Media3/ExoPlayer, Room, Retrofit/OkHttp, DataStore, and WorkManager. The repository documentation describes support for M3U/M3U8 and Xtream Codes sources, live TV, VOD, series, EPG, profiles, favourites, watch progress, and optional TMDB metadata.

The existing Android TV application is a valuable product foundation. It should be preserved and evolved—not discarded in a premature rewrite.

The other requested platforms do not currently have application projects in this repository. A shared-code strategy can reduce duplication for domain logic and playlist handling, but it cannot eliminate the need for separate platform applications, native playback integration, platform-specific input/navigation, packaging, certification, and device testing.

**Recommended direction:** retain the Android TV application as the working reference client; define stable platform-independent domain contracts; evaluate Kotlin Multiplatform for portable business logic and parsing; keep UI and playback native where the platform requires it; and make architecture decisions only after a small technical proof of concept against representative targets.

A backend is not currently evidenced in the inspected repository. Do not introduce account or billing infrastructure until the entitlement model and storefront constraints have been specified.

---

## 2. Current repository baseline

### 2.1 Verified project structure and technologies

The inspected project configuration and README establish:

| Area | Current evidence |
|---|---|
| Main application | One Gradle application module: `:app` |
| Primary platform | Android TV |
| Language | Kotlin |
| UI | Jetpack Compose and Compose for TV |
| Playback | Media3 / ExoPlayer, including HLS, DASH, and progressive TS dependencies |
| Local catalogue | Room |
| Settings | Preferences DataStore |
| Networking | Retrofit, OkHttp, kotlinx.serialization |
| Scheduling | WorkManager |
| Images | Coil |
| Optional metadata | TMDB integration |
| Dependency wiring | `IptvApp` service-locator pattern; no DI framework |
| Android minimum | API 29 |
| Android target | API 36 |
| JVM target | Java 17 |
| Build | Gradle Kotlin DSL, version catalog, KSP |

The root Gradle settings include only `:app`. No shared KMP module or other platform application module is configured in the inspected build files.

### 2.2 Existing product capabilities documented in the repository

The README and project planning documents describe the following as existing or previously validated Android TV functionality:

- M3U/M3U8 playlist ingestion.
- Xtream Codes-compatible live, VOD, and series data.
- A unified channel/content model with TV, movie, and series types.
- Local Room catalogue cache and conditional refresh using ETag / Last-Modified awareness.
- Manual refresh and optional scheduled refresh.
- Live TV categories, channel grid, D-pad controls, channel up/down, and numeric channel selection.
- Audio-track and subtitle selection.
- Playback statistics overlay.
- XMLTV EPG now/next information.
- Movie and series detail experiences.
- Series season/episode navigation.
- Continue-watching and resume progress.
- Multiple profiles, profile-scoped favourites, watch progress, and recent searches.
- Optional TMDB artwork, descriptions, popularity, related content, and trailers.

These are repository-documented capabilities. Their current behaviour should still be confirmed against the current source and device before any release claim.

### 2.3 Existing Android TV planning scope

The `.planning/` documents describe a separate v1.0 “Netflix-feel” milestone with 7 phases and 17 active requirements covering:
- Hero trailer and More Info.
- Focus/hover previews and hero backdrop changes.
- Profile picker and avatars.
- Detail-page expansion and typography.
- Skip Intro and episode artwork.
- Trending, newly added, and genre rails.
- Personalized recommendations and a separate watchlist.

The planning state records Phase 1 as not started and also mentions outstanding work-in-progress related to the TMDB movie index. These planning files are dated 14 May 2026. Their present implementation status must be reconciled with current source before execution. Preserve this detailed Android TV work; treat it as a product workstream under the broader cross-platform strategy rather than replacing it with the cross-platform roadmap.

---

## 3. Platform implementation inventory

The platform-readiness document and inspected Gradle configuration support this baseline:

| Target | Repository implementation status | Assessment |
|---|---|---|
| Android TV | Native Android app exists | Existing reference client; finish QA, signing, policy and release work |
| Android phones/tablets | No dedicated mobile UI/project evidenced | Requires adaptive touch-first application experience |
| Fire TV Android | No separate Fire TV validation evidenced | Reuse Android client where compatible; perform device and store-specific QA |
| Fire TV Vega OS | No Vega project | Separate application and SDK; Android APK is not a Vega application |
| iPhone/iPad | No Apple project | Native Apple client and Apple build/signing pipeline required |
| Samsung Tizen | No Tizen project | Separate Tizen application and certification |
| LG webOS | No webOS project | Separate webOS application and certification |
| Windows | No Windows project | Windows client, packaging, and Store workflow required |
| Roku | No Roku project | BrightScript/SceneGraph application and Roku video integration required |
| VIDAA | No VIDAA project | Vendor SDK/partner access and device validation required |
| Whale TV | No Whale TV project | Vendor SDK/partner access and device validation required |
| Titan OS | No Titan OS project | Vendor SDK/partner access and device validation required |

**Important:** Android-based Fire TV and Fire TV Vega OS are different targets. Do not count Android APK compatibility as Vega support.

No inspected evidence establishes completed non-Android platform builds, signing profiles, store listings, certification, or device test results.

---

## 4. Codebase strengths and constraints

### Strengths to preserve

1. **Working Android TV product foundation.** The app already covers meaningful IPTV player workflows; starting over would introduce unnecessary delivery and regression risk.
2. **Useful domain starting point.** M3U parsing, Xtream DTO/API integration, content typing, EPG parsing, and catalogue models are potential candidates for extraction behind platform-neutral contracts.
3. **Local-first provider configuration.** The documented approach keeps IPTV source configuration local rather than requiring a DRIFT backend to proxy every provider.
4. **Optional metadata integration.** The README states that the app should continue to function without a TMDB token.
5. **Existing automated test foundation.** The repository contains JVM unit tests, with the M3U parser identified as the most extensively tested area.
6. **Security work already present.** The repository documents Android Keystore-backed encryption for local source credentials and a redaction-aware HTTP client. This must be reviewed and reproduced with equivalent platform-specific controls elsewhere.
7. **CI baseline.** The Android GitHub Actions workflow validates the Gradle wrapper, configures JDK 17 and Android SDK packages, runs `./gradlew test`, and assembles a debug APK.

### Constraints and risks

1. **Android-specific coupling.** Compose for TV, Media3, Room, DataStore, WorkManager, Android lifecycle, and Android Keystore are not portable implementations for every target.
2. **Single-module build.** The current Gradle build has only `:app`; shared modules and platform clients do not yet exist.
3. **TV-first interaction model.** Existing screens and navigation are designed around a D-pad. Mobile requires touch-first UX and adaptive layouts; desktop requires keyboard/pointer considerations.
4. **Large UI/player source files.** Existing planning notes call out large files such as ChannelsScreen and PlayerActivity. Refactor incrementally only where it improves testability or enables a defined shared boundary.
5. **Manual device validation.** README and planning notes emphasize real Android TV hardware for focus and HDMI audio behaviour. The current CI job cannot prove real-device playback or remote-control quality.
6. **Limited test breadth.** Existing documentation says parser coverage is strongest and much of the remaining code relies on manual exploratory testing.
7. **HTTP provider compatibility.** Cleartext HTTP is enabled for providers that require it. This is a documented transport-security limitation; credentials and streams over HTTP are not protected in transit.
8. **TMDB client token exposure.** A BuildConfig value packaged in the Android app is extractable. It must not be treated as a server-side secret.
9. **Store and vendor dependencies.** Some target platforms require partner access, vendor SDKs, certification, or hardware that cannot be validated from this repository alone.
10. **Commercial system not established.** No backend, account service, entitlement service, or completed billing integration is evidenced by the inspected project configuration and documents.

---

## 5. Recommended architecture direction

### 5.1 Do not pursue a single universal UI framework as the primary goal

The target list includes Android, Apple, web-oriented smart-TV ecosystems, Roku, Windows, and vendor-specific operating systems. Their runtime, UI, playback, input, and certification requirements differ materially.

The architecture should optimize for:
- Consistent product behaviour and domain rules.
- Reusable parsing and data-normalization logic.
- Native playback reliability.
- Native input and navigation.
- Independent platform packaging and release pipelines.
- Testable contracts and shared conformance fixtures.

A single shared UI implementation should be considered only where a target's capabilities and vendor rules make it a sound choice. Do not make it a prerequisite for the whole platform portfolio.

### 5.2 Kotlin Multiplatform: recommended proof-of-concept candidate, not yet an approved commitment

Kotlin Multiplatform is a credible candidate for sharing Kotlin domain logic with Android and Apple clients. Its fit for the web-oriented TV targets, Roku, Windows, and vendor ecosystems must be assessed separately; it should not be assumed that all targets can consume one KMP runtime or artifact.

Build a small proof of concept before migrating production code. Evaluate:
- Pure Kotlin models and use cases.
- M3U parser and normalization.
- Xtream request/response contracts.
- EPG parsing.
- Error/result types.
- Unit-test reuse and test-fixture portability.
- Interoperability with Swift.
- Build and dependency support for each intended target.

If the proof of concept demonstrates value, use KMP for the domain layer shared by the platforms it genuinely supports. Keep platform-specific clients and adapters independent.

### 5.3 Proposed logical layers

The following is a target architecture proposal, not a description of modules that already exist:

**A. Domain / shared core**
- Content and playlist domain models.
- M3U parsing and normalization.
- Provider-input validation.
- Xtream and EPG domain contracts.
- Category and content classification rules.
- Use-case interfaces.
- Error/result models.
- Entitlement-domain types.
- Shared test fixtures and conformance tests.

**B. Data and integration adapters**
- Provider networking clients.
- Local catalogue persistence.
- Metadata provider integration.
- EPG ingestion and refresh.
- Credential-store interface.
- Playback queue and state mapping.
- Platform-specific implementations where runtime or API differences require them.

**C. Platform applications**
- Android phone/tablet client.
- Android TV / Android-based Fire TV client.
- Fire TV Vega client.
- iOS/iPadOS client.
- Samsung Tizen client.
- LG webOS client.
- Windows client.
- Roku client.
- VIDAA client.
- Whale TV client.
- Titan OS client.

Each client owns native UI, navigation/input, media playback, secure storage, lifecycle, packaging, and platform-specific purchase integration.

**D. Optional DRIFT services**
- Authentication and account management.
- Device registration.
- Entitlement and purchase verification.
- Customer-support operations.
- Optional metadata proxy.
- Operational monitoring.

Do not put IPTV provider credentials into this backend by default.

### 5.4 Playback abstraction

Define a small product-level playback contract, not a lowest-common-denominator media engine. It should cover the actions and state the UI needs, for example:
- Load and release media.
- Play, pause, seek, and stop.
- Current position, duration, and buffering state.
- Selected audio and subtitle tracks where supported.
- Playback errors and recoverability.
- Supported capability reporting.

Each platform implements this contract with its native media stack. The contract must allow platform-specific capabilities and limitations to be exposed rather than pretending every platform supports identical codecs, track controls, or stream types.

### 5.5 Persistence and credentials

Define interfaces for:
- Catalogue persistence.
- Settings persistence.
- Viewing progress and profile state.
- Secure credential storage.

Do not attempt to share Android Room or Android Keystore as cross-platform implementations. Retain the existing Android implementation behind adapters where practical; implement platform-appropriate persistence and secure storage for each other target.

---

## 6. Backend and entitlement assessment

No backend implementation was identified in the inspected repository baseline. The master strategy describes backend capabilities as a potential requirement, not as existing functionality.

Recommended order:
1. Decide whether user accounts are necessary for the first commercial release.
2. Define what an account provides beyond a store receipt.
3. Define device limits, recovery, offline behaviour, and support workflows.
4. Define entitlement states and transitions independently of any store.
5. Map each storefront's purchase, renewal, cancellation, refund, and restore events to those states.
6. Implement server-side verification and reconciliation where required.
7. Only then enable purchase flows.

Keep these concepts distinct:
- **Store transaction:** evidence that a storefront processed a purchase.
- **DRIFT account:** identity used for account/device management, if accounts are adopted.
- **Entitlement:** DRIFT's verified record of what product access is granted.
- **Device registration:** association between an installation/device and an account or entitlement.

Do not promise cross-store purchase recognition until legal, policy, and technical review is complete for every relevant storefront.

---

## 7. Recommended workstreams and dependencies

| Workstream | Scope | Depends on |
|---|---|---|
| A. Android TV product | Preserve and improve current client; complete existing Netflix-feel requirements | Baseline audit and regression tests |
| B. Shared domain proof of concept | KMP evaluation, parser/model extraction, conformance fixtures | Source dependency inventory |
| C. Mobile clients | Android mobile UX and iOS/iPadOS client | Product UX specification and playback contracts |
| D. TV platform clients | Tizen, webOS, Roku, Vega, VIDAA, Whale, Titan | Vendor access, SDKs, playback feasibility, UI/input specifications |
| E. Windows client | Windows UX, playback, packaging | Platform technology selection |
| F. Backend/commercial | Accounts and entitlements, only if justified | Commercial rules and storefront analysis |
| G. Release engineering | CI, signing, store assets, certification, QA matrix | Per-platform build and packaging decisions |

Parallelize discovery and vendor-access work immediately. Avoid parallel implementation against unstable shared interfaces.

---

## 8. Prioritized next steps

### Step 0 — Establish a trustworthy baseline
- Reconcile current source with the 14 May 2026 planning status.
- Confirm current uncommitted-work claims; the repository state, not the old planning note, is authoritative.
- Run and record Android unit tests and debug build.
- Identify existing test coverage and critical manual test journeys.
- Confirm Android TV device availability and representative Fire TV Android hardware.

### Step 1 — Architecture discovery
- Create a dependency map of Android-specific imports and domain logic.
- Identify exact reusable source files and their dependency chains.
- Evaluate KMP with a parser/domain proof of concept.
- Research current SDK access and media limitations for each vendor platform.
- Produce a platform-by-platform capability matrix.

### Step 2 — Stabilize boundaries in the existing Android app
- Add tests around playlist parsing, Xtream mapping, EPG parsing, refresh behaviour, and credential migration.
- Introduce interfaces only where they establish a real platform boundary.
- Keep Android TV working throughout.
- Avoid a large rewrite and avoid introducing a DI framework solely for the migration.

### Step 3 — Implement the shared-core pilot
- Extract a small, well-tested set of pure domain logic.
- Verify Android integration remains behaviourally equivalent.
- Verify Swift interoperability if KMP remains a candidate.
- Decide which targets can consume the shared core and which require independent implementations.

### Step 4 — Commit the cross-platform architecture
- Approve module boundaries and platform-specific technology choices.
- Create per-platform build skeletons only when SDK/toolchain access is available.
- Establish CI per target and shared conformance tests.
- Sequence platform work based on risk, vendor access, and launch readiness—not on an assumption that every target is equally easy.

### Step 5 — Build the commercial system only after its rules are settled
- Finalize account and device rules.
- Finalize entitlement lifecycle.
- Implement store-specific billing and verification.
- Test refunds, renewals, cancellations, restores, and revoked entitlements.

---

## 9. Risks and open decisions

| Risk / decision | Why it matters | Required action |
|---|---|---|
| KMP suitability across the full target list | Not every platform can consume the same Kotlin artifacts | Proof of concept and platform-by-platform decision |
| Smart-TV vendor access | SDKs, certification, and publishing may require partner approval | Start vendor access discovery early |
| Browser playback compatibility | CORS, authentication, certificates, codecs, and media APIs vary | Validate actual provider/stream scenarios on each target |
| Roku implementation | Requires a distinct application technology and playback integration | Separate Roku feasibility spike |
| Fire TV Vega | Separate OS and application model | Separate Vega SDK and playback spike |
| Existing Android regressions | Refactoring can affect working playback and catalogue behaviour | Regression suite and incremental changes |
| Secure-storage migration | Keystore loss/restore behaviour can affect saved credentials | Recovery tests and explicit user messaging |
| TMDB token distribution | Client-embedded values are extractable | Proxy or appropriately restricted public-client credential |
| HTTP IPTV providers | Credentials and media are exposed in transit | Clearly disclose limitation; prefer HTTPS |
| Cross-store entitlements | Store rules and receipt systems differ | Legal/policy review and verified architecture |
| Lifetime pricing | Perpetual app entitlement creates long-term support expectations | Clear terms, scope, and support policy |
| Coordinated launch | External approvals can delay individual platforms | Readiness gates and explicit launch decision process |

---

## 10. CI and verification status

The GitHub Actions run associated with the master-strategy commit was inspected:

- Workflow: **Android CI**
- Run ID: `49260522583`
- Result: **success**
- Completed steps included Gradle wrapper validation, JDK setup, Android SDK package installation, `./gradlew test`, and `./gradlew assembleDebug`.

This confirms the configured Android CI job passed for that commit. It does **not** prove:
- A release APK/AAB is correctly signed.
- The app works on every Android TV or Fire TV device.
- Playback works with every provider or stream format.
- Any non-Android platform builds or works.
- Store certification or billing is complete.

No local platforms/macos/IntelliJ build or physical-device test was performed as part of this repository review.

---

## 11. Recommended architecture decision

**Provisional recommendation:** adopt a native-client, shared-domain approach.

- Keep the existing Android TV application as the initial reference implementation.
- Evaluate Kotlin Multiplatform for pure domain logic and parsing, but do not assume it will cover all targets.
- Use native UI and native playback integrations on each platform.
- Define shared data contracts and test fixtures independently of the UI framework.
- Treat each smart-TV ecosystem and Roku as its own application target.
- Keep backend/account/billing work separate until entitlement rules are agreed.
- Do not rewrite the Android app before the proof of concept and migration plan are accepted.

This direction best balances code reuse, platform compatibility, playback reliability, and the requirement for a coordinated multi-platform product.

## 12. Audit limitations

This review used the repository's strategy, roadmap, platform-readiness, project, requirements, state, README, Gradle configuration, CI workflow, and selected core source/test files available through GitHub. It was not a complete line-by-line review of every source file, dependency, Android manifest/resource, database migration, or runtime path. The next engineering audit should inspect those areas before implementation begins.

All implementation status should be re-verified against the live `main` branch before work is assigned.


---

## 13. Kotlin Multiplatform proof-of-concept implementation

A small implementation pilot has now been created on branch `architecture/kmp-core-poc`.

### Scope moved into the shared module

- `Channel` and `ContentType` now live in `shared-core/src/commonMain`.
- `M3uParser` now lives in `shared-core/src/commonMain`.
- `CategoryFilter` now lives in `shared-core/src/commonMain`, preserving its original package and call sites.
- Their original package names are preserved, so existing Android call sites and Room mapping code continue to reference the same fully qualified types.
- The Android app now depends on `:shared-core`; the previous Android-only copies of these two source files were removed.
- The original Android parser tests remain as app-level regression tests.
- New common tests cover parsing, optional attributes, duplicate IDs, EXTGRP, quoted commas, content classification, legacy ID stability, and Xtream category-prefix matching.

### Portability changes

The previous parser used JVM-specific `Integer.toHexString` and Java `Map.merge`. The shared implementation replaces these with Kotlin common APIs. Its string-hash helper explicitly reproduces Java's 32-bit `String.hashCode()` and unsigned hexadecimal representation so existing persisted channel IDs remain stable across the extraction.

### Initial native iOS client foundation

The repository now includes an XcodeGen-defined SwiftUI application under `platforms/ios/`. Its first supported journey is intentionally narrow:
- Enter an M3U/M3U8 URL and fetch the playlist with URLSession.
- Parse it through the shared Kotlin `M3uParser`.
- Persist the playlist URL in iOS Keychain.
- Search the parsed catalogue and launch supported stream URLs with AVPlayer.

This is an initial client foundation, not feature parity. Xtream account setup, VOD/series details, profiles, EPG, advanced playback controls, localization, accessibility review, and physical-device QA remain outstanding.

### Configured KMP targets

- Android library target using Google's `com.android.kotlin.multiplatform.library` plugin.
- iOS device target (`iosArm64`).
- iOS Apple Silicon simulator target (`iosSimulatorArm64`).
- Static `DriftShared` framework binaries configured for both Apple targets, ready for Xcode integration; not yet validated by a platforms/macos/Xcode build.
- JVM target for common-code test execution on Linux CI.

This target list is intentionally limited. It does not imply direct KMP support for Roku, Tizen, webOS, VIDAA, Whale TV, Titan OS, or Fire TV Vega. The JVM target is a host-side test target, not a commitment to a JVM-based client on any additional platform.

### CI changes

The Android CI workflow now runs:
1. `./gradlew :shared-core:jvmTest`
2. `./gradlew test`
3. `./gradlew assembleDebug`

The KMP Android target is also compiled as part of the Android app dependency graph. iOS targets are configured but are not yet compiled by the Linux CI runner; iOS validation requires a macOS runner with Xcode.

### Not moved yet

The following remain Android-specific by design:
- XMLTV parser, because it currently depends on Android XML Pull Parser and returns a Room entity.
- Xtream Retrofit API and repositories, because they are coupled to OkHttp/Retrofit, Android logging, streaming response bodies, and Android coroutine dispatchers.
- Room entities, DAOs, migrations, and persistence.
- Android Keystore credential encryption and Preferences DataStore.
- Media3 playback, Compose for TV UI, Android lifecycle, and WorkManager.

These are future extraction candidates only after their domain contracts and platform adapters are specified. Do not move them wholesale into `commonMain`.

### Validation status

GitHub Actions passed for commit `60ba36828c12c720721a0bf40813e07d6ce165a9` (run `49262969543`):

- `:shared-core:jvmTest` — passed.
- `./gradlew test` — passed.
- `./gradlew assembleDebug` — passed.
- The Android KMP target was compiled and packaged as part of the Android app dependency graph.

This validates the initial Android integration and common-code tests on the JVM. It does **not** validate physical Android TV playback or any non-Android TV platform.

A macOS GitHub Actions run for commit `8209e1d20e6c24693dc8f60a03206eef570e9e8a` (run `49269044006`) also succeeded:
- Xcode version verification — passed.
- `:shared-core:linkDebugFrameworkIosSimulatorArm64` — passed.
- The static `DriftShared.framework` was built for the iOS Simulator target.

This is the first verified Apple-toolchain build of the shared module. It validates framework compilation only; it does **not** validate a SwiftUI app, Swift interoperability in a real app target, simulator launch, physical-device playback, signing, or App Store readiness.

A subsequent CI run for the updated PR head `e0c3a1d2634387e9171ac2ac286b5716638963c7` also passed (run `49265255986`):
- Shared KMP JVM tests — passed, including Java-compatible hash edge cases.
- Android unit tests — passed.
- Android debug APK assembly — passed.

The same run validates the added common tests and README/mobile-readiness documentation changes. It still does not validate iOS binaries or physical-device behavior.

### Technical references

- [Kotlin Multiplatform supported platforms](https://kotlinlang.org/docs/mpp-supported-platforms.html)
- [Kotlin/Native target support and host requirements](https://kotlinlang.org/docs/native-target-support.html)
- [Google's Android Gradle library plugin for KMP](https://developer.android.com/kotlin/multiplatform/plugin)
- [Kotlin Multiplatform compatibility guide](https://kotlinlang.org/docs/multiplatform/multiplatform-compatibility-guide.html)
