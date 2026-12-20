# DRIFT Android mobile readiness

**Status:** Initial implementation and source-validation UI regressions merged; not release-ready  
**Reviewed against:** `platforms/android/src/main/AndroidManifest.xml` and the current Android TV application structure (16 December 2026)
**Purpose:** Define the safe path from the existing TV-only Android app to a coordinated Android phone/tablet client.

## Evidence in the current manifest

The existing application is configured for television distribution and interaction:

- `android.software.leanback` is declared with `android:required="true"`.
- The main activity has the `LEANBACK_LAUNCHER` category, but no standard `LAUNCHER` category.
- The main activity is locked to landscape orientation.
- The main activity hosts the existing Compose for TV navigation and screens.
- Touchscreen hardware is optional, which is appropriate for TV compatibility but does not make the UI mobile-ready.

As originally configured, the TV variant is an Android TV application. The repository now adds a separate `mobile` product flavor with application ID `com.drift.iptvplayer.mobile` and a standard phone/tablet launcher. A successful build does not by itself mean that the mobile experience is release-ready.

## Recommended implementation approach

Do not simply remove the Leanback requirement or add a phone launcher category to the current manifest. That would make the package appear eligible for phones without providing a suitable mobile experience, and could regress the TV listing or launch behavior.

The first mobile application target is now implemented as a product flavor while preserving the working TV client. Continue to extract reusable Android code into Android library modules with clear boundaries:

1. **Shared domain:** retain platform-neutral models, parsing and business rules in `:shared-core` where KMP support is verified.
2. **Android data/integration:** progressively extract provider networking, Android persistence, settings and repository implementations into Android library modules. Keep Room, DataStore, Keystore, WorkManager and Android networking adapters Android-specific.
3. **TV application:** preserve the existing Leanback launcher, landscape behavior, D-pad navigation, Compose for TV screens and Media3 integration.
4. **Mobile application:** the `mobile` flavor now has a standard `MAIN` + `LAUNCHER` entry and touch-first source/catalogue screens. Continue with adaptive portrait/landscape layouts, phone/tablet window-size handling and mobile-specific playback controls.

A Gradle product-flavor approach may be viable if the UI and manifest differences remain manageable. Prefer separate application modules if TV and mobile navigation, lifecycle, dependencies or release configuration diverge substantially. Make that decision after mapping the existing activity and UI dependencies.

## Implemented mobile foundation

- Separate `mobile` product flavor and `com.drift.iptvplayer.mobile` application ID.
- Standard launcher entry; Leanback is optional for the mobile variant and the TV launcher category is removed.
- Touch-first M3U URL, local M3U/M3U8 file and Xtream source setup using the existing encrypted SettingsStore, with URL/credential validation, a 50 MB local-import limit, format and entry validation, and app-private file storage.
- Up to eight saved playlists with add, switch, rename and confirmed delete actions. Duplicate names are rejected case-insensitively; local files are retained while referenced by another saved playlist.
- Catalogue refresh, content-type filtering, category chips, searchable category-picker sheet, channel search, adaptive one-/multi-column catalogue cards, locally cached EPG now/next programme labels for mapped live channels, active-profile switching, profile creation/rename/deletion, kids-profile editing, profile-scoped favourite toggling/filtering, and adult-category filtering, and playback launch for playable TV/VOD entries through a touch-first mobile player surface backed by the existing Media3 playback engine. The mobile player provides seek, play/pause, audio/subtitle selection, subtitle delay, aspect-ratio controls, live channel selection, error recovery and next-episode actions.
- Kids Mode PIN setup, change and removal. Leaving a Kids profile, turning Kids Mode off, or deleting a Kids profile requires the PIN. The PIN is stored as a salted hash.
- The existing `tv` flavor keeps the original application ID and TV launcher configuration.

The mobile variant compiles in Android CI. This is build validation only, not a physical phone/tablet test.

## Remaining mobile work

- Expand automated Compose UI and accessibility coverage for source setup, playlist management, category selection, navigation, favourites, Continue Watching and playback entry. Profile menu, profile creation dialog and active-profile selection have smoke coverage. Merged UI tests now verify malformed M3U URLs and Xtream server URLs containing embedded credentials are rejected before network requests. Playlist import and playlist-management changes also have Android unit/build coverage.
- Validate adaptive catalogue and detail layouts on compact phones, foldables and expanded tablets; refine breakpoints and density after device testing.
- Replace D-pad-only assumptions with touch, back gesture and accessibility-friendly interaction.
- Validate the new mobile-specific player controls, orientation changes, picture-in-picture feasibility and background playback behavior on physical phones/tablets.
- Review permissions, exported components, deep links, notification behavior and Android backup policy.
- Confirm application IDs, signing, versioning, store listing and upgrade/migration behavior.
- Add Compose UI tests for source setup, playlist add/switch/rename/delete, category selection, navigation and playback entry, plus emulator/device coverage; keep TV-specific regression tests. JVM tests cover M3U/Xtream source validation, imported-file repository behavior, and playlist-name policy.
- Validate source credential storage and migration behavior on both app targets before release.

## Release gate

Do not mark Android mobile ready until:

- A standard launcher entry is available and the app is discoverable on supported phones/tablets.
- Core journeys work without a remote control.
- Compact and expanded layouts pass accessibility and usability review.
- Live/VOD/series playback, audio/subtitle selection, resume and error handling are tested on representative devices.
- The mobile playback screen is touch-first and exposes seeking, audio/subtitle tracks, subtitle delay, aspect ratio, live channel selection and playback recovery without regressing the TV player surface.
- The mobile catalogue exposes a profile-scoped Continue Watching rail for in-progress series episodes. Selecting an episode returns to its series detail, where the existing next-up logic resumes the saved episode position.
- Existing Android TV installation, data, navigation and playback remain unaffected.
- Google Play metadata, privacy disclosures, signing and policy review are complete.

## Explicit non-goals

This work does not make Fire TV Vega, Tizen, webOS, Roku, VIDAA, Whale TV or Titan OS Android targets. Those remain separate platform clients with their own SDKs, media APIs, certification and release pipelines.
