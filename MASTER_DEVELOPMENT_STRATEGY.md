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

All target platforms must be considered in product requirements, architecture, planning, and quality assurance from the beginning. Development may proceed in parallel where practical, but the public release strategy is a coordinated multi-platform launch—not an Android-first public launch followed by later platform releases.

## 2. Product definition and boundaries

DRIFT is an IPTV player only. It does not provide, sell, host, bundle, or distribute television channels, playlists, films, series, or IPTV subscriptions.

Users supply their own compatible playlist or provider details, such as:
- M3U/M3U8 playlist URLs or files.
- Xtream Codes-compatible server, username, and password details.

Users are responsible for ensuring that they have the rights and permissions required to access the content they add.

The product must remain useful without any optional metadata provider. Third-party metadata can enrich the experience, but must not be required for core playlist management or playback.

## 3. Target platforms

The product strategy covers all of the following targets:

| Platform | Target form factor | Current implementation status |
|---|---|---|
| Android | Phones and tablets | Separate touch-first `mobile` flavor with M3U URL/file and Xtream sources, up to three saved playlists with add/switch/rename/delete, searchable Live/Movies/Series catalogues, favourites, EPG Now/Next, Continue Watching, adaptive cards and a dedicated mobile player. Android playlist import, playlist management, saved-playlist validation, catalogue filtering and mobile profile create/rename/delete (including kids profiles) are merged with Android CI passing. Not release-ready: Compose UI/accessibility tests, lifecycle/PiP assessment, physical-device/provider QA, signing, store assets, privacy review and Play submission remain. |
| Android TV | Smart TVs and TV devices | Existing native implementation remains the reference Android TV client; regression QA continues. |
| Fire TV (Android-based) | Fire TV devices running compatible Android-based Fire OS | Android TV compatibility foundation only; device-specific QA and Amazon Appstore release remain. |
| Fire TV Vega OS | Fire TV devices running Vega OS | Not implemented; separate SDK/client required. |
| iOS and iPadOS | iPhone and iPad | Native SwiftUI client is merged: M3U/Xtream catalogues, XMLTV Now/Next, Keychain credentials, local profile management/favourites/watch progress, and AVPlayer transport, audio/subtitle, speed, display and recovery controls. Open PR #71 adds local M3U/M3U8 file import, background file validation and Live/Movies/Series M3U filters; Android CI passed and iOS Simulator CI is queued for the latest head. Accessibility/localization, XCTest/UI automation, physical-device/provider QA, signing, privacy declarations and App Store submission remain. |
| Samsung Tizen | Samsung Smart TVs | Not implemented; vendor SDK and media API validation required. |
| LG webOS | LG Smart TVs | Not implemented; vendor SDK and media API validation required. |
| Windows | Desktop and compatible Windows devices | Not implemented; client stack and playback integration to be selected. |
| Roku | Roku streaming devices and TVs | Not implemented; BrightScript/SceneGraph client required. |
| VIDAA | Compatible VIDAA televisions | Not implemented; vendor SDK and partner access to be validated. |
| Whale TV | Compatible Whale TV devices | Not implemented; vendor SDK and partner access to be validated. |
| Titan OS | Compatible Titan OS televisions | Not implemented; vendor SDK and partner access to be validated. |

A platform being listed as a target does not mean it is already implemented, technically validated, certified, or available in a store. Maintain an evidence-based platform-readiness document and update it as work is completed.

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

A backend may be required for account management and commercial entitlements. Design it around clear, independently testable responsibilities:
- Account registration, authentication, and recovery.
- Device registration and management.
- Subscription and lifetime entitlement records.
- Store-purchase verification and entitlement reconciliation.
- Restore-purchase workflows where applicable.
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

The active execution order is intentionally narrower than the full long-term platform strategy:

1. Finish and harden core player functionality across the existing Android TV, Android mobile, and iOS clients: M3U/M3U8 and Xtream compatibility, large and malformed playlist handling, catalogue refresh, XMLTV/EPG, playback reliability and recovery, resume/watch progress, audio/subtitle selection, and actionable error states.
2. Finish the Android phone/tablet application: source setup and saved-playlist management, Live/Movies/Series browsing, search/categories, profiles and Kids Mode, favourites, Continue Watching, EPG, touch playback controls, adaptive layouts, accessibility, lifecycle handling, and automated UI/regression coverage.
3. Finish the native iOS/iPadOS application: M3U/Xtream source management, local imports, Live/Movies/Series browsing, XMLTV EPG, profiles and Kids Mode, favourites/watch progress, AVPlayer controls and recovery, accessibility, UI automation, and Swift/Kotlin integration validation.
4. Run integrated regression and release-readiness reviews across the core and both mobile clients. Keep CI green, resolve regressions, and update the platform-readiness evidence. Physical-device/provider QA, signing, privacy declarations, and store approval must remain explicit external release gates until actually completed.
5. Only after the core player and both mobile applications meet their functional and automated-validation exit criteria, resume TV-specific expansion beyond the existing Android TV client. Commercial infrastructure follows the agreed platform and product readiness decisions; do not let billing work displace core/mobile completion.

Do not start a new TV platform workstream or commercial implementation while items 1–4 have unresolved engineering work. Do not mark a feature complete based solely on a successful compile; require targeted tests and integration evidence. Never claim physical-device validation, signing, certification, or store approval without evidence.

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
