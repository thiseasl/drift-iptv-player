# Contributing to DRIFT

This repository contains multiple independently built clients and shared services. Keep changes scoped to the owning platform and preserve the dependency boundaries in [docs/architecture.md](docs/architecture.md).

## Repository layout

- `platforms/android`: Android TV and mobile app (Gradle module `:app`).
- `platforms/ios`, `platforms/macos`, `platforms/tvos`: native Apple clients and XcodeGen projects.
- `platforms/roku`, `platforms/vega`: native Roku and Fire TV Vega clients.
- `platforms/web-tv-app`: browser TV application and vendor staging.
- `platforms/web-tv-core`: browser-TV domain logic and tests.
- `platforms/tizen`, `platforms/webos`, `platforms/vidaa`, `platforms/whale`, `platforms/titan`: vendor packaging/deployment metadata.
- `platforms/windows`: WinUI 3 and WebView2 host.
- `shared-core`: portable Kotlin Multiplatform domain code.
- `supabase`, `website`: entitlement backend and customer website.
- `docs`: architecture, security, product decisions and release evidence.

## Engineering rules

1. Keep platform UI separate from parsing, provider URL construction, entitlement policy and persistence rules.
2. Keep media engines, secure storage, lifecycle and remote/focus handling behind platform-specific adapters.
3. Do not persist IPTV provider passwords outside an approved OS secure store. Never log credentials, tokens, activation secrets or full credential-bearing URLs.
4. Bound network timeouts and response sizes. Validate URLs before network access and avoid forwarding credentials across origins or redirects.
5. Keep migrations additive and review migration ordering, row-level security and rollback implications.
6. Add regression coverage with every behavior change. Prefer deterministic fixtures and tests that do not require real provider credentials.
7. Update `docs/platform-readiness.md` when implementation or validation status changes. Distinguish CI evidence from physical-device, vendor certification and store approval.
8. Do not describe hosted HTML5 staging as a native vendor application or mark a platform release-ready based only on compilation.

## Formatting conventions

The root `.editorconfig` is the baseline: UTF-8, LF, final newline, trimmed trailing whitespace, two-space indentation by default and four-space indentation for Kotlin, Java, Swift, C#, XAML and XML. Follow the language's established formatter and idioms; avoid unrelated whole-file formatting churn in functional changes.

- Kotlin: official Kotlin style; keep Gradle configuration Kotlin DSL.
- Swift: use clear value types, explicit access control where useful, and structured concurrency; keep SwiftUI views focused.
- TypeScript/JavaScript: retain strict TypeScript settings and ESM conventions; avoid `any` where a concrete type is practical.
- BrightScript: keep SceneGraph components and task nodes narrowly scoped.
- SQL: use ordered, descriptive migrations and explicit policy definitions.
- Markdown: use descriptive headings, concise sections and fenced code blocks with language identifiers.

## Validation commands

Run the narrowest relevant checks while developing, then run the complete affected-platform regression set before merging.

### Android and shared Kotlin

```sh
./gradlew test
./gradlew :shared-core:jvmTest
./gradlew assembleTvDebug assembleMobileDebug
```

### Browser TV core and app

```sh
cd platforms/web-tv-core && npm ci && npm test
cd ../web-tv-app && npm ci && npm run build
```

### Fire TV Vega

```sh
cd platforms/vega
npm ci
npm run typecheck
npm run test:validation
npm run test:licensing
npm run test:request-generation
npm run test:playlist-limits
npm run test:adaptive-playback
npm run test:installation-id
``

### Apple clients

Use the repository's `.github/workflows/ios-ci.yml`, `macos-ci.yml` and `tvos-ci.yml` as the authoritative CI build/test entry points. XcodeGen project definitions live in `platforms/ios/project.yml` and `platforms/macos/project.yml`.

### Backend and website

Use `.github/workflows/supabase-ci.yml` and `website-ci.yml` as the authoritative validation entry points. Do not run production migrations or use production payment credentials for local tests.

### Roku and Windows

Use `.github/workflows/roku-ci.yml` and `windows-ci.yml`. Vendor SDKs, signing identities and physical devices may be required for packaging or hardware validation.

## Pull requests

- Keep one coherent concern per change set and explain user-visible behavior.
- Include affected platforms, security implications, tests run and known validation gaps.
- Do not merge a failing or stale branch. Rebase or recreate it from current `main` and rerun affected checks.
- Never commit local SDK configuration, signing material, service-role keys, payment secrets, provider credentials or generated build output.
- Preserve the release gates in [docs/platform-readiness.md](docs/platform-readiness.md); passing CI is not store or device certification.
