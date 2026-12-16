# DRIFT pricing, billing and entitlement specification

**Status:** Approved commercial pricing; Supabase entitlement/device foundation implemented; production billing remains disabled.
**Applies to:** All DRIFT client platforms and storefronts.

## 1. Canonical launch pricing

These are the approved DRIFT prices. The €24.99 lifetime price is the approved standard launch price.

| Offer | Customer price | Billing | Access |
|---|---:|---|---|
| Free trial | €0.00 for 7 days | No charge during the eligible trial period | Full Premium access during the trial |
| Yearly Premium | €9.99 | Recurring annual subscription | Premium while the subscription is active |
| Lifetime Premium | €24.99 | One-time purchase | Lifetime DRIFT Premium entitlement |

The standard lifetime price is €24.99. Do not introduce a separate launch promotion unless the product owner explicitly approves a future pricing change.

## 2. Product boundaries

DRIFT is a media-player application only. A Premium purchase unlocks DRIFT software features; it does not provide IPTV playlists, channels, provider credentials, films, series, or any media subscription. Users supply sources they are authorised to access.

A lifetime purchase is a one-time DRIFT app entitlement, not a promise that every third-party service, platform, or operating system will be supported forever. Store-specific terms and the DRIFT EULA must explain the scope clearly.

## 3. Entitlement model

Use a platform-neutral entitlement contract so each native client can consume the same product rules:

- `FREE_TRIAL`: active only until the recorded trial expiry.
- `PREMIUM_YEARLY`: active while the verified subscription is entitled; expires after cancellation/period end or billing failure according to storefront state.
- `PREMIUM_LIFETIME`: non-expiring one-time entitlement.
- `FREE`: no active trial or paid entitlement.

Entitlement state must be derived from verified purchase/receipt data, not from a client-side boolean, local clock, editable preference, or untrusted callback. Keep purchase state separate from IPTV provider credentials and playlist data.

The contract should expose at least: entitlement type, active flag, start time, expiry time (nullable for lifetime), source storefront, verification state, and last verification time. Clients must handle pending, cancelled-but-still-active, expired, refunded, revoked, grace-period, billing-retry, and temporarily-offline states.

## 4. Trial behavior

- Trial duration is seven days and grants the full Premium feature set.
- Do not charge during the trial itself.
- Trial eligibility and whether a payment method is required are controlled by each storefront's supported offer rules.
- Clearly disclose any automatic conversion to a paid annual subscription before a user accepts a store-managed trial that converts to paid billing.
- Show the trial end date and renewal price where required by store policy.
- Prevent repeated local reinstalls or profile resets from granting additional trials. Trial eligibility must be tied to a trusted store/account identity or a backend-controlled account policy.
- If a storefront cannot offer the intended seven-day trial in a compliant way, document the platform-specific behavior; never simulate a store subscription or bypass its purchase rules.

## 5. Store and cross-platform rules

Apple, Google Play, Amazon and any other storefront each have their own product identifiers, billing APIs, trial eligibility, tax display, refund, restore and policy requirements. Configure products separately in each store and use the store's required purchase flow for digital features.

Do not assume that a purchase in one storefront automatically unlocks a build distributed by another storefront. Cross-store recognition requires a deliberate account-linking design, server-side receipt verification, privacy disclosures, fraud controls and confirmation that each applicable store permits the flow. Until that is implemented and tested, describe purchases as applying to the relevant storefront/platform purchase channel.

Required implementation gates before enabling purchases:
1. Supabase is the selected backend implementation baseline. Its initial PostgreSQL schema and authenticated device registration/revocation and entitlement-snapshot functions are implemented. Provision and secure the production project, define operational ownership, region, backups and secrets before production use.
2. Define Supabase Auth sign-in/recovery UX, device limits and cross-platform recognition rules.
3. Create and verify each storefront's product IDs and price tiers.
4. Implement native purchase, acknowledgement/finish-transaction, restore, pending and error handling.
5. Verify receipts/tokens server-side and securely persist entitlement events.
6. Implement trial eligibility, cancellation, renewal, refunds, revocation and subscription grace/retry behavior.
7. Add privacy policy, terms/EULA, refund/support instructions and store disclosures.
8. Test sandbox purchases, renewals, refunds, revocations, reinstall, device migration and offline startup on every platform.
9. Keep production purchase entry points disabled until all required gates pass.

## 6. Naming and configuration

Use these stable internal offer keys in shared specifications and analytics:

- `drift_trial_7d`
- `drift_premium_yearly`
- `drift_premium_lifetime`

These are internal keys, not promised storefront product IDs. Store-specific SKU/product identifiers must be created and recorded separately after the production project and storefront configuration are ready. Never hard-code a store's localized price string: use the storefront's localized product display price at checkout, while keeping the approved EUR launch prices as the commercial baseline.

## 7. Acceptance criteria

- Source code, UI, documentation and store listings consistently present €24.99 as the standard lifetime price.
- Standard lifetime is €24.99; no separate launch promotion is currently approved.
- Annual Premium is €9.99/year.
- Trial is seven days at €0.00 with full Premium access, subject to storefront offer eligibility.
- Lifetime and annual entitlements cannot be forged by editing local app data.
- Restore and receipt verification work before production purchases are enabled.
- Store-specific limitations and cross-store behavior are accurately disclosed.
