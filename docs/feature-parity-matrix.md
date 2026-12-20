# DRIFT feature parity matrix

**Review date:** 21 December 2026  
**Legend:** YELLOW = implemented, not fully tested on devices. RED = missing or incomplete. BLOCKED = needs hardware, signing, store access or legal identity. GREEN is reserved for implemented **and** tested features. No cell is GREEN yet because physical-device and store validation are still outstanding.

This matrix covers the ten publication targets. Fire TV here means the Android Fire TV flavor. Vega OS remains a separate Fire TV client and is tracked in `docs/platform-readiness.md`. VIDAA, Whale TV, Titan OS, tvOS, Roku and Windows share the same installed-app feature set as the packaged TV / native clients and remain YELLOW until device QA.

| Feature | iOS | iPadOS | Android | Android Tablet | Android TV | Google TV | Fire TV | Samsung Tizen | LG webOS | macOS |
|---|---|---|---|---|---|---|---|---|---|---|
| M3U / M3U8 | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Xtream Codes | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Multiple saved sources | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Playlist rename / delete | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Connection test | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Auto / manual refresh | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Secure credential storage | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Playlist import / export | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Live TV catalogue / search / favourites | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Channel logos | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Now / Next EPG | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Full EPG schedule | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Programme descriptions | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Movies / Series / episodes | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Continue Watching / resume | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Search history | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Play / pause / seek / retry | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Audio / subtitle selection | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| External subtitles | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Aspect ratio | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Playback speed | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Profiles / Kids Mode / PIN | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Trial / Device ID / QR activation | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| In-app Help | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| App UI language packs | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW | YELLOW |
| Physical-device QA | BLOCKED | BLOCKED | BLOCKED | BLOCKED | BLOCKED | BLOCKED | BLOCKED | BLOCKED | BLOCKED | BLOCKED |
| Store signing / publication | BLOCKED | BLOCKED | BLOCKED | BLOCKED | BLOCKED | BLOCKED | BLOCKED | BLOCKED | BLOCKED | BLOCKED |

Legal pages remain drafts until the business identity is supplied. Production Stripe secrets and store certificates are external blockers. Premium checkout stays website-only; native store billing is not part of the product.
