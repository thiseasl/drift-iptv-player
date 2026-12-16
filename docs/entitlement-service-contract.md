# DRIFT account and entitlement service contract

**Status:** Supabase is the implementation baseline for the first backend increment. Production project ownership, region and store-verification credentials remain deployment gates.
**Authority:** `docs/billing-and-entitlements.md` remains the source of truth for prices and commercial rules.

## 1. Service boundaries

The service owns DRIFT accounts, trusted trial eligibility, device registrations, purchase verification, and the resulting Premium entitlement. It does not proxy IPTV traffic, store playlists, collect provider credentials, or distribute media.

Clients must never be authoritative for paid access. A locally cached entitlement is an offline convenience only; the server's verified state is authoritative.

Keep storefront verification behind adapters. Each adapter accepts the minimum platform purchase evidence, validates it with the relevant store service, normalizes the result, and emits an immutable purchase event. The API layer must not contain store-specific verification logic.

## 2. Logical resources

- **Account** — stable DRIFT identity, verified login methods, status, creation time.
- **Device** — account association, platform, app instance identifier, last seen, revocation state. Do not use invasive hardware fingerprinting.
- **Purchase** — storefront, environment (sandbox/production), product identifier, opaque store transaction reference, original transaction reference where available, verification status, purchase/expiry timestamps, revocation/refund state.
- **Entitlement** — account, entitlement type, active interval, source purchase/event, computed status and last verification time.
- **Trial grant** — account/store identity binding, eligibility decision, start and expiry timestamps, policy version.
- **Event ledger** — append-only normalized purchase and account events with idempotency keys and audit timestamps.

Store only the purchase evidence and personal data required for verification, support, fraud prevention and legal obligations. Never store raw payment card details or IPTV provider passwords.

## 3. Initial API contract

All endpoints require HTTPS. Authenticated endpoints require a short-lived access token and account-scoped authorization. Exact paths may be versioned during implementation, but semantics must remain stable.

### Account and devices

- `POST /v1/accounts` — create an account using the selected identity flow.
- `GET /v1/me` — return account status and registered devices.
- `POST /v1/devices` — register the current app installation; enforce the published device limit.
- `DELETE /v1/devices/{deviceId}` — revoke a device registration.
- `POST /v1/account/recovery` — initiate the selected account-recovery flow.

### Trial and entitlement

- `POST /v1/trials/eligibility` — evaluate eligibility; this endpoint must not grant a trial.
- `POST /v1/trials` — create a trial only after trusted eligibility checks and policy acceptance.
- `GET /v1/entitlements/me` — return the effective entitlement and relevant state transitions.
- `POST /v1/entitlements/refresh` — request a server-side refresh from known verified store records; never accept a client-supplied active flag.

### Purchases and restore

- `POST /v1/purchases/verify/{store}` — submit store-specific signed transaction data or purchase token for server-side verification.
- `POST /v1/purchases/restore/{store}` — reconcile purchases for the authenticated account using the store's supported restore mechanism.
- `POST /v1/webhooks/{store}` — receive authenticated store server notifications and reconcile the affected transaction.

Purchase verification requests must be idempotent. Return a normalized purchase state and the resulting entitlement; do not expose secrets or full store payloads to clients.

## 4. Normalized entitlement response

Example shape (field names are illustrative until the API schema is versioned):

```json
{
  "entitlement": "PREMIUM_YEARLY",
  "active": true,
  "startsAt": "2026-12-14T12:00:00Z",
  "expiresAt": "2027-12-14T12:00:00Z",
  "store": "google_play",
  "verification": "verified",
  "lastVerifiedAt": "2026-12-14T12:01:00Z",
  "gracePeriodEndsAt": null
}
```

Allowed entitlement values: `FREE_TRIAL`, `PREMIUM_YEARLY`, `PREMIUM_LIFETIME`, `FREE`.

Clients must also be able to represent pending verification, offline/stale cache, billing retry, grace period, cancellation that remains active until period end, expiry, refund, and revocation. A lifetime entitlement has no expiry timestamp.

The current Supabase `entitlement-snapshot` read function includes the selected grant status in `entitlement.status`. Only server-verified `active`, `grace_period`, and `billing_retry` grants can authorize access, and each remains bounded by its verified start and expiry timestamps. A revoked, unverified, pending, expired, or future-dated grant never unlocks Premium. Client applications cannot create or mutate grants.

## 5. Verification and security requirements

- Verify purchase tokens/transactions with the storefront server APIs; never trust a client assertion or screenshot.
- Verify package/bundle identity, product identifier, transaction state, environment, purchase ownership and expiry.
- Validate webhook signatures/authenticity and fetch authoritative transaction state rather than trusting notification payloads alone.
- Use idempotency keys and unique constraints on store transaction identifiers to prevent duplicate grants.
- Process refunds, chargebacks, revocations, subscription renewals and expirations as state transitions in the event ledger.
- Encrypt sensitive data in transit and at rest; keep store API credentials in a managed secret store, not source control or app binaries.
- Rate-limit account, trial, restore and verification endpoints; add abuse monitoring without collecting unnecessary device fingerprints.
- Enforce account ownership on every resource lookup and device action.
- Keep an audit trail for support and reconciliation, with retention and deletion policies documented before launch.

## 6. Trial policy

The commercial baseline is seven days at €0 with full Premium access. The service must not assume every store offers identical trial mechanics.

Eligibility must use a trusted account/store identity and the applicable store's eligibility result. Reinstalling the app, clearing local data, creating a profile, or changing devices must not reset trial eligibility. The service must not grant repeated trials if store identity cannot be verified; return a clear unsupported/unknown eligibility state instead.

Whether a payment method is required and whether a trial converts to a paid subscription are storefront-specific. The UI must display the actual store terms and renewal price before acceptance.

## 7. Decisions still required before implementation

The following are intentionally unresolved; do not invent defaults in client code:

1. Supabase project owner, production region, environments and operational ownership.
2. Supabase Auth sign-in methods and account-recovery experience.
3. Device limit and device replacement policy; the initial registration API does not impose a cap.
4. Whether cross-store account linking is allowed by each target storefront and the intended customer experience.
5. Store product identifiers, regional price tiers, tax display and promotion dates.
6. Trial policy per storefront, including conversion behavior.
7. Data residency, retention, privacy notice, deletion and support workflows.
8. Monitoring, incident response, backups and production environment ownership.

The Supabase schema and authenticated device/entitlement read APIs are being implemented as the first increment. The remaining decisions must be recorded before production account, purchase or trial flows are enabled.

## 8. Production release gates

Do not enable production purchase buttons until account security, native store purchase flows, server verification, restore, renewal, refund/revocation processing, support tooling, legal disclosures, and sandbox/device tests have passed for each store. A successful backend unit test or client-side mock is not proof of purchase readiness.
