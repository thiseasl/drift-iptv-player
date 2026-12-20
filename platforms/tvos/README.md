# DRIFT Apple TV (tvOS) foundation

The tvOS target is a separate SwiftUI application and does not reuse the iPhone/iPad navigation layout.

## Included in this foundation

- Native SwiftUI Apple TV app target with Siri Remote focusable controls.
- HTTPS M3U/M3U8 playlist loading with a 25 MB streaming import ceiling and a bounded request timeout.
- Xtream Codes over HTTPS with Live TV, Movies, Series, seasons and episodes; Xtream credentials are stored in the device-only Keychain.
- Basic EXTINF name and group-title parsing, channel search and category filtering.
- Up to eight profiles with 24-character names. Favourites, Recently Watched and Continue Watching are stored separately for each profile, and the original device-wide library migrates into the Default profile.
- Kids Mode hides provider-labelled adult titles and stops an already-open adult item. A 6–12 digit PIN is stored as a salted Keychain hash and is required to leave Kids Mode, disable it, delete a Kids Mode profile, or change the PIN. This is a label filter, not a ratings authority.
- Persistent favourites keyed by a SHA-256 digest of the stream URL, with a favourites-only catalogue filter.
- Optional XMLTV guide URL stored in Keychain, with bounded HTTPS download, timezone-aware programme parsing and Now/Next display matched by M3U `tvg-id`.
- Xtream XMLTV Now/Next loading matched by provider EPG channel identifiers.
- Persistent Recently Watched history keyed by the same non-reversible digest, capped at 50 items and recorded only after AVPlayer begins advancing playback.
- Persistent Continue Watching positions keyed by a SHA-256 digest, restored when playback starts and cleared when a programme reaches its final minute.
- Native AVPlayer/VideoPlayer playback for formats supported by the Apple TV OS media stack.
- Bounded automatic retries for transient AVPlayer network failures and stalls, with a user-visible retry status.
- Explicit playback cleanup when leaving the player screen.
- Secure persistence of the active HTTPS playlist URL in the Apple Keychain, restricted to the current device.
- Source and stream URL validation that rejects embedded user-info and URL fragments.

## Known limitations

This remains an Apple TV client under active development, not a certified release. Accessibility review and provider/device QA remain. Xtream source credentials are accepted only from HTTPS servers and are stored in the device-only Keychain. AVPlayer format support is limited to formats Apple TV natively supports; DASH and arbitrary MPEG-TS playback are not promised. Physical Apple TV validation of profile switching, Keychain PIN entry and playback is still required.

The current implementation accepts HTTPS M3U, XMLTV and Xtream server URLs only. HTTP provider URLs are rejected rather than weakening App Transport Security globally. Any future exception must be narrowly scoped, reviewed against Apple's media-streaming exception guidance, and justified during App Store review.

## Build

The DRIFTtvOS XcodeGen scheme builds for a generic tvOS Simulator destination. CI validates compilation; a physical Apple TV, signing profile, App Store metadata and certification/release checks are still required.
