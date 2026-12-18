# DRIFT IPTV Player — Consolidated Project Context

Last consolidated: 2026-12-18  
Repository: https://github.com/thiseasl/drift-iptv-player

This document consolidates the user's decisions, requirements, project history, implementation notes, and outstanding work from prior DRIFT conversations. Treat explicit user requirements below as product constraints. Treat implementation/PR status as historical reports that must be verified against the current repository and CI before claiming completion.

## 1. Product vision

DRIFT is an IPTV **player only**. It does not provide, sell, host, or bundle TV channels, playlists, or streaming subscriptions. Users supply their own lawful IPTV provider credentials or playlist sources.

The goal is a polished, reliable, commercial multi-platform player, published through the relevant app stores/platform stores, with a consistent brand and feature set.

## 2. Target platforms

The user wants DRIFT developed for:
- iPhone
- iPad
- Android phones
- Android tablets
- Android TV
- Amazon Fire TV
- Samsung Smart TV
- LG Smart TV
- macOS (explicitly added later)

Do not treat Android TV as the only target. Mobile applications are the second major priority after core playback. TV platforms follow mobile, and commercial infrastructure follows the core apps, unless a dependency requires earlier groundwork.

## 3. Product and UX requirements

Core product capabilities:
- M3U/M3U8 playlist support
- Xtream Codes account integration
- Live TV catalogue and navigation
- Movies catalogue
- Series and episode catalogue
- Categories, filtering, and search
- Favourites
- Watch history/progress
- Continue Watching
- EPG integration using XMLTV, including Now/Next
- Reliable playback, buffering recovery, and error handling
- Play, pause, seek, resume
- Audio-track and subtitle selection
- Aspect-ratio controls
- Playback speed controls where supported
- Consistent, platform-appropriate layouts and navigation
- Secure credential storage
- Clear handling of invalid credentials, unavailable streams, network failures, and provider errors

The player must not imply that DRIFT supplies content. Provider credentials and user playlist data should be handled securely and never exposed in logs.

## 4. Development priorities

The user's requested order is:

1. **Finish core player functionality first**
   - Playback reliability and recovery
   - Play/pause/seek/resume and watch-state persistence
   - Audio/subtitle selection
   - Aspect ratio
   - Live TV navigation
   - EPG
   - M3U and Xtream compatibility
   - Error handling
   - Broad regression and real-device testing

2. **Finish mobile applications**
   - iPhone/iPad and Android phones/tablets
   - Secure credential storage
   - Live TV, Movies, Series
   - Search, categories, favourites
   - Continue Watching and watch history
   - EPG
   - Mobile-specific layouts and testing

3. **Implement and finish TV applications**
   - Android TV and Amazon Fire TV
   - Samsung TV
   - LG TV

4. **Commercial infrastructure**
   - Website purchase and device activation
   - QR-code entry point from the app
   - Subscription/lifetime entitlement validation
   - Operational and security hardening

5. **macOS application**
   - Include macOS in the overall platform architecture and delivery plan; do not silently omit it.

The user repeatedly asked for substantial, parallel progress and end-to-end implementation rather than stopping after a roadmap, review, or small isolated task. However, report actual completed work accurately and do not claim changes, merges, tests, or releases that have not been performed and verified.

## 5. Technical foundations and repository history

Historical technical details reported:
- Android implementation: Kotlin, Gradle, Jetpack Compose
- Playback: AndroidX Media3 / ExoPlayer
- Persistence: Room
- Networking: Retrofit / OkHttp
- TMDB integration was present in the project
- Android minimum API 29; compile/target API 36 (as reported)
- Java 17 (as reported)
- Android TV interface originally developed using a Television 1080p virtual device
- Development environment: IntelliJ IDEA on an Intel Mac

Repository:
- Current repository: `thiseasl/drift-iptv-player`
- The user approved a fresh private GitHub repository/history, preserving source and required Apache notices.
- Earlier repository: `drift-iptv-player-old`
- Git identity previously configured as Thiseas Panagiotis Leonidou / thiseasl.
- Historical commits reported: `887df34` initial import and `64cb539` security/CI hardening.

Historical PR #1 work reported merged to main at `64cb539`:
- AES/Android Keystore credential encryption and migration
- Log redaction
- SECURITY.md and README updates
- GitHub Actions
- Tests, debug build, and CI reported passing
- Risks noted at the time: TMDB token embedded in APK; HTTP provider interception risk

These details are snapshots from earlier conversations, not proof of the current branch state. Verify repository and workflow state before relying on them.

## 6. Previously reported feature foundations

The following foundations were reported across earlier development updates:
- M3U/M3U8 playlist parsing
- Xtream Codes integration
- Live TV catalogue
- Movies catalogue
- Series and episode catalogue foundations
- Category browsing and filtering
- Search
- Favourites
- Watch-progress tracking
- Continue Watching foundations
- XMLTV EPG integration on mobile
- EPG Now/Next on mobile
- Playback controls on Android and iOS
- Audio and subtitle selection foundations
- Playback speed and aspect-ratio controls on iOS
- Bounded playback recovery on Android
- Bounded AVPlayer recovery in the iOS development branch

Do not interpret “foundation” as fully production-ready. Validate implementation completeness, platform parity, tests, and real playback before marking each item done.

## 7. Historical PR and CI notes

Previously reported work:
- PR #85: M3U parser regression tests — reported merged
- PR #86: Android mobile Picture-in-Picture — reported merged
- PR #87: iOS saved playlists, Kids Mode, recovery, and XCTest setup — Android CI reported passed; iOS CI was queued at the time
- PR #88: Mobile filtering and Xtream regression tests — Android CI was running at the time
- PR #89: Improved playback recovery for temporary HTTP errors — Android CI was running at the time

Additional reported changes:
- Added an iOS XCTest target
- Updated iOS CI to run simulator tests rather than only build
- Made iOS playlist deletion safer by restoring credentials if deletion fails
- Improved recovery for HTTP 408, 425, and 429

All statuses above are historical. Re-check the PRs, branch, merge state, and latest CI runs.

## 8. Commercial model and activation — explicit user decisions

The user explicitly decided:
- **No in-app purchases.**
- A QR code inside DRIFT opens the DRIFT website.
- Customers purchase access to the **player only**, not channels or content.
- Purchase options are yearly or lifetime.
- Payment takes place on the website, not inside the app.
- Activation is tied to a device identifier displayed inside the app.
- The user wants the identifier presented as a MAC address/device ID on every supported device category: TVs, phones, and computers.
- Once activated, the purchase is permanently bound to that device. It cannot be transferred or replaced.
- If the customer buys a new TV/device, they must purchase again for the new device.
- The identifier must be visible in the app so the customer can enter/use it on the website.

Pricing discussed:
- Initial proposals: €10 yearly and €15 lifetime.
- Then: €9.99 yearly and €14.99 lifetime.
- A later lifetime price proposal was €24.99.
- Most recent remembered proposal: €9.99 yearly and €24.99 lifetime. Treat pricing as proposed, not confirmed final pricing, unless the user confirms it.

**Important engineering validation:** A true hardware MAC address is not consistently available to ordinary apps on modern iOS, Android, desktop, and smart-TV platforms; MAC randomization/privacy restrictions and platform APIs differ. Do not silently substitute a different identifier while claiming it is the MAC address. Preserve the user's requirement for a visible, stable, non-transferable device identity, then investigate platform-specific feasibility and propose a technically honest cross-platform device-ID design. Clearly explain any platform limitation and obtain a decision before changing the product rule. Activation must also be designed to resist spoofing, reinstall/reset abuse, and unauthorized entitlement reuse.

## 9. Brand and design

- App name: **DRIFT**
- Brand concept: drifting-car smoke forming a play-button symbol.
- The user edited Jetpack Compose theme colours and branding.
- Aim for a polished, modern, premium media-player interface with consistent identity across platforms.
- Preserve the DRIFT name and visual direction unless the user changes them.

## 10. Testing and release expectations

Before calling the app complete:
- Run unit, integration, UI, and platform-specific tests.
- Validate M3U and Xtream parsing against representative valid and malformed inputs.
- Test HLS and DASH compatibility where supported.
- Test live streams, VOD, series/episodes, audio tracks, subtitles, aspect ratios, seek/resume, and EPG.
- Exercise temporary HTTP errors, timeouts, rate limits, offline/reconnect, expired credentials, and provider failures.
- Test playback recovery without infinite retry loops.
- Validate credential encryption, migration, log redaction, and secret handling.
- Test on simulators/emulators and physical devices for each supported platform.
- Check accessibility, remote-control navigation on TV, responsive layouts, performance, memory, and lifecycle handling.
- Verify store-specific packaging, signing, privacy disclosures, permissions, and submission requirements.
- Never mark a platform complete solely because it compiles.

## 11. Outstanding work to verify and complete

Use the repository's actual current state to create a fresh, evidence-based checklist. At minimum verify:
- Core playback reliability and cross-format compatibility
- Complete M3U and Xtream flows
- Complete EPG and Now/Next behavior
- Complete Movies/Series/episode experience
- Persistence, favourites, history, and Continue Watching
- Android mobile production readiness
- iOS mobile production readiness
- Android TV and Fire TV production readiness
- Samsung TV implementation
- LG TV implementation
- macOS implementation
- Cross-platform architecture and feature parity
- Device identity and activation design feasibility
- Website checkout, yearly/lifetime entitlements, QR flow, and activation API
- Security review and privacy compliance
- Automated CI/test coverage and release pipelines
- Store assets, documentation, and release readiness

## 12. Collaboration and reporting rules

- The user wants implementation, not repeated promises or progress-only responses.
- Make meaningful, coherent batches of changes and keep work moving across independent areas where practical.
- Do not ask for confirmation for decisions already explicitly made.
- Do not silently reverse product constraints, especially player-only scope, no IAP, website checkout, and one-device non-transferable activation.
- Be transparent about external dependencies, platform limitations, incomplete work, failing tests, and anything that cannot be implemented from the available environment.
- Distinguish clearly between implemented, tested, merged, and released.
- Give concise but concrete progress updates with changed files/PRs, test results, and remaining blockers.
