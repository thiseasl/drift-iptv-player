# DRIFT Android mobile readiness

**Status:** Not implemented  
**Reviewed against:** `app/src/main/AndroidManifest.xml` and the current Android TV application structure  
**Purpose:** Define the safe path from the existing TV-only Android app to a coordinated Android phone/tablet client.

## Evidence in the current manifest

The existing application is configured for television distribution and interaction:

- `android.software.leanback` is declared with `android:required="true"`.
- The main activity has the `LEANBACK_LAUNCHER` category, but no standard `LAUNCHER` category.
- The main activity is locked to landscape orientation.
- The main activity hosts the existing Compose for TV navigation and screens.
- Touchscreen hardware is optional, which is appropriate for TV compatibility but does not make the UI mobile-ready.

As configured, this is an Android TV application. A successful build does not mean that it is discoverable or usable as a normal phone/tablet app.

## Recommended implementation approach

Do not simply remove the Leanback requirement or add a phone launcher category to the current manifest. That would make the package appear eligible for phones without providing a suitable mobile experience, and could regress the TV listing or launch behavior.

Use a separate mobile application target while preserving the working TV client. Before creating that target, extract reusable Android code into Android library modules with clear boundaries:

1. **Shared domain:** retain platform-neutral models, parsing and business rules in `:shared-core` where KMP support is verified.
2. **Android data/integration:** progressively extract provider networking, Android persistence, settings and repository implementations into Android library modules. Keep Room, DataStore, Keystore, WorkManager and Android networking adapters Android-specific.
3. **TV application:** preserve the existing Leanback launcher, landscape behavior, D-pad navigation, Compose for TV screens and Media3 integration.
4. **Mobile application:** create a separate app target with a standard `MAIN` + `LAUNCHER` entry, adaptive portrait/landscape layouts, touch navigation, phone/tablet window-size handling and mobile-specific playback controls.

A Gradle product-flavor approach may be viable if the UI and manifest differences remain manageable. Prefer separate application modules if TV and mobile navigation, lifecycle, dependencies or release configuration diverge substantially. Make that decision after mapping the existing activity and UI dependencies.

## Required mobile work

- Design mobile-first onboarding and M3U/Xtream source entry.
- Add adaptive layouts for compact phones and expanded tablets.
- Replace D-pad-only assumptions with touch, back gesture and accessibility-friendly interaction.
- Review player controls, orientation changes, picture-in-picture feasibility and background playback behavior.
- Review permissions, exported components, deep links, notification behavior and Android backup policy.
- Confirm application IDs, signing, versioning, store listing and upgrade/migration behavior.
- Add mobile UI tests and emulator/device coverage; keep TV-specific regression tests.
- Validate source credential storage and migration behavior on both app targets before release.

## Release gate

Do not mark Android mobile ready until:

- A standard launcher entry is available and the app is discoverable on supported phones/tablets.
- Core journeys work without a remote control.
- Compact and expanded layouts pass accessibility and usability review.
- Live/VOD/series playback, audio/subtitle selection, resume and error handling are tested on representative devices.
- Existing Android TV installation, data, navigation and playback remain unaffected.
- Google Play metadata, privacy disclosures, signing and policy review are complete.

## Explicit non-goals

This work does not make Fire TV Vega, Tizen, webOS, Roku, VIDAA, Whale TV or Titan OS Android targets. Those remain separate platform clients with their own SDKs, media APIs, certification and release pipelines.
