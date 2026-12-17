# DRIFT — Master Development Strategy

**Status:** Master product and engineering strategy  
**Repository:** `thiseasl/drift-iptv-player`  
**Product:** DRIFT — Premium IPTV Player  
**Commercial model:** 7-day free trial (€0), €9.99/year Premium and €24.99 lifetime Premium  
**Release approach:** Coordinated multi-platform launch

---

## 1. Product vision

Build DRIFT into a premium, reliable, modern IPTV player available across the major mobile, television, and desktop platforms.

DRIFT should deliver a consistent product identity, feature set, user experience, account model, and commercial offering. Platform-specific implementation should use each operating system's native capabilities where necessary, while shared product logic and specifications should reduce duplication and keep behaviour consistent.

All target platforms must be considered in product requirements, architecture, planning, and quality assurance from the beginning. Development may proceed in parallel where practical, but the public release strategy is a coordinated multi-platform launch—not an Android-first public launch followed by later platform releases. The canonical repository boundaries, dependency direction, shared-core policy and incremental refactoring sequence are defined in [docs/architecture.md](docs/architecture.md); implementation and reviews must follow that contract.

## 2. Product definition and boundaries

DRIFT is an IPTV player only. It does not provide, sell, host, bundle, or distribute television channels, playlists, films, series, or IPTV subscriptions.

Users supply their own compatible playlist or provider details, such as:
- M3U/M3U8 playlist URLs or files.
- Xtream Codes-compatible server, username, and password details.

Users are responsible for ensuring that they have the rights and permissions required to access the content they add.

The product must remain useful without any optional metadata provider. Third-party metadata can enrich the experience, but must not be required for core playlist management or playback.

## 3. Target platforms

The repository now contains implementation foundations across mobile, TV and desktop targets, including the newly initiated native macOS client. Use `docs/platform-readiness.md`, `docs/android-mobile-readiness.md`, and `docs/phase-3-tv-platform-scope.md` as the detailed evidence sources. A code foundation or successful CI run is not proof of physical-device compatibility, certification, or store availability.

| Platform | Current implementation status | Remaining release gates |
|---|---|---|
| Android phones and tablets | Separate touch-first Kotlin/Compose `mobile` flavor with M3U URL/file and Xtream setup, saved playlists, Live/Movies/Series, search/categories, profiles/Kids Mode, favourites, EPG Now/Next, Continue Watching and a mobile Media3 player. Android CI has passed unit tests, APK assembly and emulator UI smoke tests. | Finish UI/accessibility coverage, adaptive phone/tablet/foldable validation, lifecycle/PiP checks, physical-device/provider QA, signing, privacy review and Play submission. |
| Android TV / Google TV | Established native Kotlin/Compose for TV and Media3 client; remains the reference Android TV implementation. | Complete playback/remote regression, representative physical-device and codec testing, signing, store assets and release review. |
| Fire TV (Android-based) | Reuse of the Android TV application is the intended route where Fire OS/API compatibility permits; not a separately validated release. | Fire OS compatibility, Amazon remote/input behaviour, physical-device playback, packaging and Amazon Appstore review. |
| Fire TV Vega OS | Separate React Native/Vega client. Live catalogue foundation and Xtream Movies/Series, categories, episode browsing and native playback URL handling are merged; Vega TypeScript CI has passed. | Complete and validate adaptive HLS/DASH playback, persistence, EPG/remote UX, SDK packaging and physical-device QA. |
| iOS and iPadOS | Native SwiftUI/AVPlayer client with M3U/Xtream, local M3U/M3U8 import, XMLTV EPG, Keychain credentials, profiles/Kids Mode, favourites, watch progress, Continue Watching and playback controls/recovery. | Complete successful simulator CI, UI/accessibility automation, physical iPhone/iPad and provider QA, signing, privacy declarations and App Store submission. |
| Samsung Tizen | Browser-runtime TV client with Samsung AVPlay adapter, browser fallback, remote/media-key handling, audio/subtitle selection, aspect controls, buffering/completion status and AVPlay runtime-error session cleanup. Web TV application CI has passed. | Physical Samsung TV and codec validation, lifecycle/recovery QA, signed WGT packaging and Samsung certification. |
| LG webOS | Browser-runtime TV client with webOS metadata, browser playback and Back-key handling; audio/subtitle selection is available where the runtime exposes standard HTML media track APIs. Web TV application CI has passed. | Dedicated webOS media/lifecycle adapter, remote/focus and codec validation, physical-device QA, signed IPK packaging and LG certification. |
| Roku | Native BrightScript/SceneGraph client with M3U/Xtream Live/Movies/Series, XMLTV Now/Next, search/categories, source-scoped registry-backed favourites (SHA-256 source keys with one-time legacy migration) and bounded playback retries. Roku compiler CI has passed. | Saved-source management, secure credential strategy, watch progress, physical-device/feed-size/timezone QA and Roku certification. |
| Apple TV (tvOS) | No complete tvOS client yet; the native iOS SwiftUI client and Apple shared-core framework provide a starting point. | Build a dedicated tvOS target, Siri Remote UX, TV layouts, persistence/playback parity, simulator/device tests and App Store readiness. |
| Hisense VIDAA | No complete native client confirmed. | Confirm SDK/partner access, implement the client and platform adapters, then test, package and certify. |
| macOS | Native desktop client foundation is being added with SwiftUI, AVKit and shared Kotlin targets for Intel and Apple Silicon. | Complete playlist/source management, Xtream, XMLTV, profiles, watch progress, desktop playback controls, keyboard/remote UX, Intel/Apple Silicon CI and physical-device QA, signing/notarization and distribution. |
| Windows | No complete Windows client or distribution package confirmed. | Select a supported Windows stack and playback approach, implement the client, test and package for Microsoft Store. |
| Whale TV and Titan OS | No complete native clients confirmed. | Validate vendor SDKs, partner access, media/input capabilities, implementation scope and distribution requirements before committing release dates. |

The approved Phase 3 TV scope is eight platform families: Android TV/Google TV, Android-based Fire TV, Fire TV Vega OS, Samsung Tizen, LG webOS, Apple tvOS, Roku and Hisense VIDAA. Windows, Whale TV and Titan OS remain additional roadmap targets and must not be advertised as supported until their own clients and release gates are complete. Panasonic support requires model/OS-specific feasibility assessment.

## 4. Product experience and functional scope

### 4.1 Playlist and provider management
- Add, edit, remove, and manage multiple playlists or provider connections.
- Support M3U/M3U8 and Xtream Codes-compatible inputs.
- Validate inputs and provide actionable connection and parsing errors.
- Refresh and update playlist data.
- Display relevant connection or subscription-expiry information when the provider exposes it.
- Store credentials securely using each platform's appropriate secure-storage facility.
- Avoid exposing credentials in logs, analytics, crash reports, screenshots, or support diagnostics.

### 4.2 Live TV
- Channel lists and categories.
- Search, favourites, and recently watched channels.
- EPG integration and programme information where data is available.
- Fast channel switching and playback recovery.
- Audio-track and subtitle selection where supported by the stream and platform.
- Clear loading, buffering, unavailable-channel, and network-error states.

### 4.3 Movies
- Movie catalogue and category browsing.
- Artwork, genres, descriptions, and detail pages when metadata is available.
- Search and filtering.
- Playback, resume watching, recently watched, favourites, and watchlist.

### 4.4 Series
- Series catalogue, seasons, and episodes.
- Episode descriptions and artwork where available.
- Continue-watching support.
- Next-episode navigation.
- Skip-intro functionality where reliable timing data is available.
- Favourites and watchlist.

### 4.5 Electronic Programme Guide
- Programme schedule views.
- Current and upcoming programme details.
- Navigation between channels and time periods.
- Graceful handling of missing, stale, or incomplete EPG data.

### 4.6 Profiles and personalization
- User profiles where supported by the product architecture.
- Favourites, watchlists, viewing history, and continue-watching state.
- Optional recommendations based on available catalogue and viewing signals.
- Clear profile separation and privacy expectations.

### 4.7 Premium product experience
- Consistent DRIFT visual identity, with a polished dark interface and restrained cyan, electric-blue, and violet accents.
- Responsive layouts for touch, remote-control, keyboard, and pointer input.
- Accessible focus states, readable typography, and predictable navigation.
- Smooth transitions without sacrificing startup time, playback stability, or responsiveness.

Feature parity should be tracked explicitly. Where a platform cannot support a feature, document the limitation and provide an intentional platform-appropriate alternative rather than silently omitting it.

## 5. Architecture principles

### 5.1 Evaluate the shared-code strategy before committing
Conduct a documented technical evaluation of Kotlin Multiplatform and credible alternatives. Compare:
- Target-platform coverage and maturity.
- Native playback integration and codec/container support.
- TV remote and focus-navigation capabilities.
- UI implementation choices and their long-term maintenance cost.
- Secure storage, networking, persistence, background work, and lifecycle integration.
- Store requirements, packaging, signing, certification, and developer tooling.
- Team skills, build complexity, testing strategy, and total cost of ownership.

Do not assume that one framework can deliver every target with equal quality. Choose a pragmatic architecture that maximizes reuse without forcing unsuitable abstractions onto platforms with different runtime, UI, playback, or store constraints.

### 5.2 Shared domain capabilities

A first Kotlin Multiplatform module is now merged as `:shared-core`. It currently shares the `Channel` / `ContentType` model, M3U/M3U8 parser, and Xtream category-prefix filtering. Android, iOS device, iOS Simulator, and JVM test targets are configured; a static `DriftShared.framework` is exposed for Swift.

A separate TypeScript package at `platforms/web-tv-core` provides M3U parsing, category filtering and Xtream URL builders for web-runtime TV clients. An initial browser app at `platforms/web-tv-app` now supports M3U/Xtream live loading, catalogue search/filtering, browser video playback and remote-keyboard focus navigation. Type-check and build CI passes. This is not yet a Tizen/webOS/VIDAA/Whale/Titan certified app; vendor media adapters, packaging, certification and device QA remain. These shared-code approaches are deliberately separated by platform runtime rather than forcing one framework everywhere.

Where technically appropriate, share:
- Domain models and common product rules.
- Playlist parsing and normalization.
- Provider-input validation.
- Networking contracts and error models.
- Catalogue and EPG normalization.
- Entitlement and account-domain models.
- Common use-case specifications.
- Test fixtures and conformance tests.

Keep platform-specific concerns behind clear interfaces. These include playback engines, secure storage, UI, focus and remote navigation, file access, background execution, notifications, lifecycle, and store billing.

### 5.3 Native platform integration
Use native or platform-supported technology where it provides the best reliability and user experience. The architecture assessment should consider:
- Android and Android TV: Kotlin, Jetpack Compose where appropriate, and Media3/ExoPlayer or a validated alternative.
- iOS and iPadOS: Swift and SwiftUI, with native playback integration.
- Samsung: Tizen-supported application technologies and media APIs.
- LG: webOS-supported application technologies and media APIs.
- Windows: a supported Windows application stack and playback integration.
- Roku: BrightScript and SceneGraph, subject to Roku platform capabilities.
- Fire TV Vega OS: Vega-compatible application tooling and APIs; do not assume Android APK compatibility.
- VIDAA, Whale TV, and Titan OS: validate each vendor's current SDK, supported languages, media capabilities, certification, and distribution process.

### 5.4 Architecture deliverables
Before major implementation changes, produce and maintain:
1. Architecture decision records for major technology choices.
2. A platform capability and feature-parity matrix.
3. Shared-domain module boundaries and platform adapter contracts.
4. Data-flow and security diagrams.
5. API and backend contracts.
6. Build, test, signing, packaging, and release plans for every target.

## 6. Backend, accounts, and entitlements

**Backend implementation baseline: Supabase.** The first backend increment is now merged: PostgreSQL tables for device registrations, entitlement grants, purchase transactions and a provider-event ledger; row-level security; and authenticated Edge Functions for device registration, device revocation and entitlement snapshots. Deno formatting/type-check CI is in place.

This is a backend foundation, not a production billing service. No production Supabase project has been provisioned or connected to the apps. Supabase Auth sign-in/recovery UX and client integration remain pending. The current API does not impose a device limit, create trials or accept purchase claims.

Extend the service through independently testable responsibilities:
- Account registration, authentication and recovery through Supabase Auth.
- Client integration for device registration and management.
- Trusted seven-day trial eligibility and grant policy.
- Apple App Store, Google Play and Amazon receipt/token verification.
- Authenticated store notifications, idempotent event processing and entitlement reconciliation.
- Restore-purchase workflows, renewals, grace periods, refunds, chargebacks and revocations.
- Customer-support operations and auditable entitlement changes.

Keep IPTV provider credentials on the user's device by default. Do not send playlist URLs or provider credentials to DRIFT servers unless a separately justified feature requires it, the user is clearly informed, and appropriate security and privacy controls are implemented.

Define account and device rules before implementation, including:
- Device limits and device replacement.
- Account recovery.
- What happens when a subscription expires.
- Offline entitlement behaviour.
- Refunds, chargebacks, and revoked purchases.
- Whether and how purchases made through one storefront can be recognized on another platform.

Do not promise cross-store unlocking until storefront rules, technical feasibility, receipt validation, account linking, and legal requirements have been reviewed and implemented. A purchase through one store must not be assumed to unlock apps distributed through another store.

## 7. Pricing and commercial model

The currently agreed pricing direction is:

| Offering | Price |
|---|---:|
| Free trial | 7 days |
| Yearly Premium | €9.99 per year |
| Lifetime Premium | €24.99 once |

The approved launch pricing is €9.99 per year or €24.99 lifetime, following a 7-day free trial. No separate launch promotion is currently approved.

“Lifetime” means a perpetual entitlement to the DRIFT application software under the published terms. It does not include IPTV content, provider subscriptions, channels, or third-party services. Do not promise that third-party platforms or services will be supported forever.

Before enabling payments, define and implement:
- Trial eligibility, start, end, and conversion behaviour.
- Renewal, cancellation, grace periods, and expiration.
- Refund and chargeback handling.
- Taxes, currencies, storefront price tiers, and regional availability.
- Purchase verification and restore flows.
- Support and dispute-handling processes.

Payments must remain disabled until billing integration, server-side verification where applicable, restore purchases, account/device rules, customer support, legal disclosures, and end-to-end tests are ready for the relevant storefronts.

## 8. Security, privacy, and data protection

Security is a product requirement across every platform.

- Use platform secure storage for credentials, tokens, and sensitive local settings.
- Use HTTPS for DRIFT backend communication.
- Handle IPTV providers that only expose HTTP as an explicit transport-security limitation; explain the risk and do not imply that HTTP traffic is encrypted.
- Redact credentials, tokens, and sensitive URLs from logs and diagnostics.
- Never commit production credentials, API secrets, signing keys, keystores, or local configuration files.
- Do not hardcode server-side secrets in client applications.
- Treat values embedded in an application package, including client-side API tokens, as extractable.
- Review authentication, authorization, rate limiting, abuse prevention, and account recovery.
- Define data minimization, retention, deletion, consent, and privacy disclosures.
- Ensure analytics and crash reporting do not collect playlist credentials or viewing data beyond what is necessary and disclosed.
- Document platform-specific backup, restore, and secure-storage failure behaviour.

Any migration involving stored credentials must be reviewed for data-loss risks, device restore behaviour, and recovery instructions.

## 9. Metadata enrichment

TMDB or another metadata service may be used to enrich movie and series catalogues with artwork, descriptions, genres, and related information.

Requirements:
- Core playback and playlist functionality must work without metadata enrichment.
- Review the provider's current API terms, attribution rules, branding requirements, and permitted use.
- Do not assume a token embedded in a client app is secret.
- Prefer a backend proxy or a client-distribution token with appropriate restrictions, monitoring, and abuse controls.
- Provide graceful fallbacks when metadata is unavailable or mismatched.

## 10. Development programme

Work should be organized into coordinated workstreams with shared dependencies and integration checkpoints.

### Phase 1 — Product and technical audit
- Inspect the entire current repository and existing Android TV implementation.
- Record implemented, partial, missing, and unverified functionality.
- Review code quality, architecture, data storage, networking, playback, security, and tests.
- Inventory reusable components and platform-specific dependencies.
- Establish the baseline build and test status.
- Reconcile existing Android TV feature plans with this cross-platform strategy without discarding useful detailed plans.

**Exit criteria:** An evidence-based current-state assessment, risk register, and prioritized implementation plan.

### Phase 2 — Architecture and infrastructure
- Complete the framework and platform-technology evaluation.
- Define shared-domain boundaries and native adapter contracts.
- Define backend and entitlement architecture.
- Establish repository conventions, CI strategy, test fixtures, and platform build pipelines.
- Document technical decisions and unresolved vendor dependencies.

**Exit criteria:** Approved architecture, platform matrix, integration contracts, and delivery plan.

### Phase 3 — Shared DRIFT core
- Implement shared models, parsing, validation, normalization, and business rules where appropriate.
- Establish stable contracts for platform playback, secure storage, persistence, and networking.
- Build automated tests and cross-platform conformance fixtures.
- Preserve existing Android TV behaviour while extracting or refactoring shared capabilities safely.
- Validate the SwiftUI client against the exported KMP framework in macOS CI.

**Exit criteria:** Shared capabilities pass automated tests and are consumable by the platform applications.

### Phase 4 — Platform application development
Develop the target applications as coordinated workstreams:
- Android phones and tablets.
- Android TV.
- Fire TV Android.
- Fire TV Vega OS.
- iPhone and iPad.
- Samsung Tizen.
- LG webOS.
- Windows.
- Roku.
- VIDAA.
- Whale TV.
- Titan OS.

Implement native input/navigation, playback, storage, lifecycle, packaging, and accessibility for each target. Work may proceed in parallel when architecture and staffing permit. Track platform blockers independently and do not treat a platform as complete merely because shared code compiles for it.

**Exit criteria:** Each target meets its defined functional, quality, packaging, and certification-readiness gates.

### Phase 5 — Backend and commercial functionality
- Implement accounts and authentication if required by the approved product design.
- Implement device management and entitlement services.
- Integrate each storefront's purchase and restore workflow.
- Implement trial and subscription lifecycle handling.
- Verify purchase events and entitlement changes.
- Complete customer-support and account-recovery workflows.

**Exit criteria:** End-to-end commercial flows are tested for every applicable storefront, with cross-store behaviour explicitly defined.

### Phase 6 — UI/UX and product quality
- Apply the DRIFT design system consistently.
- Validate mobile touch experiences and TV remote-control experiences.
- Refine onboarding, playlist setup, empty states, errors, search, details, and playback.
- Validate accessibility, localization readiness, and performance.
- Conduct usability testing across representative device classes.

**Exit criteria:** Product experience meets agreed design, usability, and performance criteria on every target.

### Phase 7 — Integration and testing
- Unit, integration, and platform-specific tests.
- Playlist parsing and large-catalogue tests.
- Playback tests across supported formats, codecs, and network conditions.
- EPG and metadata failure tests.
- Credential-storage and migration tests.
- Entitlement, purchase, restore, refund, and expiration tests.
- Lifecycle, memory, startup, navigation, and long-session tests.
- Device and OS-version compatibility testing.
- Security and privacy review.
- Regression testing across all platforms after shared-core changes.

**Exit criteria:** Release candidates pass the agreed quality gates, with no unresolved release-blocking defects.

### Phase 8 — Store and launch preparation
- Developer accounts, signing, certificates, and provisioning.
- Store listings, screenshots, descriptions, age ratings, and privacy declarations.
- Platform-specific review and certification.
- Official website and landing page.
- Pricing and terms presentation.
- Support channels, FAQ, and legal pages.
- Crash reporting and analytics with privacy controls.
- Launch communications and operational readiness.

**Exit criteria:** All target applications are approved or otherwise demonstrably ready for their intended distribution channels, and launch operations are prepared.

### Phase 9 — Coordinated multi-platform launch
- Coordinate release timing across the target platforms.
- Prepare staged rollout and rollback procedures where stores support them.
- Monitor crashes, playback failures, purchase verification, support volume, and service health.
- Communicate platform availability accurately.
- If an external store approval or vendor dependency prevents a target from launching in the planned window, make an explicit business decision and communicate the actual availability. Never claim that an unapproved or unavailable platform has launched.

**Exit criteria:** Coordinated release is executed with operational monitoring and support in place.

## 11. Quality and release gates

Every platform must be assessed against common product expectations and platform-specific requirements.

Core quality areas:
- Reliable app startup and navigation.
- Responsive playback start and channel switching.
- Stable playback over extended sessions.
- Correct handling of supported stream formats and codecs.
- Resilience to slow, unstable, or interrupted networks.
- Efficient memory and CPU usage.
- Large-playlist parsing and browsing performance.
- Secure credential storage and safe diagnostics.
- Correct lifecycle and background/foreground behaviour.
- Accessible controls and input navigation.
- Clear error messages and recoverable failure states.
- Store policy, privacy, signing, and certification compliance.

Maintain a release checklist per platform. A platform is not release-ready until its actual device testing, packaging, signing, store requirements, and critical user journeys have been verified.

## 12. Business and launch readiness

Prepare the operational foundations alongside engineering:
- Official DRIFT website and product landing page.
- Clear feature comparison and pricing pages.
- Terms of service and privacy policy.
- IPTV content responsibility and acceptable-use disclosures.
- Customer support contact and support process.
- FAQ and troubleshooting guides.
- Store listing assets and platform-specific marketing material.
- Privacy-conscious product analytics and crash monitoring.
- A process for handling billing questions, refunds, and account issues.

## 13. Working instructions for Codex and contributors

Treat this document as the master product and development strategy. The current GitHub repository is the source of truth for project work.

1. Read this strategy, `docs/drift-product-roadmap.md`, `docs/platform-readiness.md`, and the existing `.planning/` documents before proposing major changes.
2. Inspect the actual code before describing a feature as implemented.
3. Preserve existing working functionality and document behavioural changes.
4. Do not discard detailed Android TV plans; align them under the broader strategy.
5. Do not develop or plan the product as an Android-only release.
6. Include every target platform in architecture, product requirements, planning, and QA from the beginning.
7. Use parallel workstreams where practical, while respecting architecture and integration dependencies.
8. Define shared specifications, interfaces, and test fixtures before duplicating platform behaviour.
9. Use platform-native implementation where required for playback, UI, storage, lifecycle, and certification.
10. Never commit credentials, secrets, signing material, or local machine configuration.
11. Add or update tests for behaviour changes and shared logic.
12. Run relevant builds and tests; report exactly what ran and what did not.
13. Document major technical choices, trade-offs, assumptions, and unresolved questions.
14. Keep the product roadmap and platform-readiness document current.
15. Track external SDK, vendor, store approval, certification, and hardware dependencies as explicit blockers.
16. Use the repository's configured contributor identity, `thiseasl`, for commits.
17. Use feature branches and pull requests for substantial changes; keep changes reviewable.
18. Never claim a platform, feature, build, test, or release is complete unless there is evidence.
19. Do not enable payments or publish commercial claims until the corresponding implementation and policy requirements are verified.
20. Prefer incremental, testable improvements over a large rewrite without a validated migration plan.

## 14. Immediate execution priorities

The current programme has four coordinated workstreams. Core player and mobile remain the highest product priorities, while independent TV implementation and CI work may proceed in parallel when it does not destabilize shared contracts or mobile releases.

1. **Finish Phase 1 — Core Player Functionality.** Audit and harden M3U/M3U8 and Xtream compatibility, large/malformed playlist handling, refresh and caching, XMLTV/EPG, playback lifecycle and recovery, resume/watch progress, audio/subtitle/aspect controls, error states and long-session stability. Require targeted automated tests and representative device/provider validation.
2. **Finish Phase 2 — Android and iOS mobile applications.** Complete source setup and saved-playlist journeys, Live/Movies/Series browsing, search/categories, profiles/Kids Mode, favourites, Continue Watching, EPG, touch-first playback, responsive layouts, accessibility, lifecycle handling and automated UI/regression coverage. Complete physical phone/tablet QA and store preparation.
3. **Continue Phase 3 — TV applications in parallel where safe.** Complete Android TV and Android-based Fire TV validation; finish Vega adaptive playback and persistence; finish Tizen/webOS media, lifecycle and remote-control adapters; complete Roku multi-source management, validate device-scoped credential encryption and finish watch-progress/device QA; and implement tvOS and VIDAA after SDK/device feasibility is confirmed. Keep Windows, Whale TV and Titan OS as separately scoped roadmap targets.
4. **Build Phase 4 — Commercial infrastructure.** The 7-day trial, €9.99/year and €24.99 lifetime pricing are approved and documented. Supabase is the backend implementation baseline and its initial schema/read APIs are merged. Provision the production project, select Supabase Auth sign-in/recovery methods, define device limits and cross-store rules, then integrate clients and implement trusted trial grants, store receipt verification, native billing, restore, renewal/refund/revocation handling, website, support and legal disclosures. Keep production purchase entry points disabled until end-to-end storefront tests pass.
5. **Complete product-wide release readiness.** Run cross-platform regression, security/privacy and accessibility reviews; validate real devices and provider streams; prepare signed packages, store assets and certification submissions; and coordinate launch only when each platform is genuinely approved and ready.

Do not declare a phase complete based solely on a successful compile or a merged pull request. Record automated CI, physical-device QA, signing, certification and store approval as separate evidence-based gates. Do not invent vendor access, device results, billing-provider decisions or store approvals.

## 15. Definition of success

DRIFT succeeds when it is one coherent product and brand with:
- A consistent product specification and commercial model.
- A secure and maintainable shared domain architecture where reuse is appropriate.
- High-quality applications built for each supported platform.
- Reliable playback, playlist management, and user experience.
- A clear account and entitlement model.
- Verified billing and store compliance.
- Documentation, CI/CD, testing, support, and operational processes.
- A coordinated multi-platform launch, subject to actual store and vendor approvals.

The goal is not simply to port an Android application to other devices. The goal is to build DRIFT as a complete, sustainable, premium cross-platform product.
