import { type Grant, resolveActiveGrant } from "./entitlements.ts";

const NOW = Date.parse("2026-12-17T00:00:00.000Z");

function assertEqual<T>(actual: T, expected: T, message: string): void {
  if (actual !== expected) {
    throw new Error(
      `${message}: expected ${String(expected)}, received ${String(actual)}`,
    );
  }
}

function grant(overrides: Partial<Grant> = {}): Grant {
  return {
    entitlement_type: "PREMIUM_YEARLY",
    status: "active",
    source_store: "apple",
    product_key: "drift_premium_yearly",
    starts_at: "2026-12-01T00:00:00.000Z",
    expires_at: "2027-12-01T00:00:00.000Z",
    verified_at: "2026-12-16T00:00:00.000Z",
    revoked_at: null,
    ...overrides,
  };
}

Deno.test("active yearly grant is selected", () => {
  assertEqual(
    resolveActiveGrant([grant()], NOW)?.entitlement_type,
    "PREMIUM_YEARLY",
    "yearly grant",
  );
});

Deno.test("verified grace-period and billing-retry grants retain access until expiry", () => {
  assertEqual(
    resolveActiveGrant([grant({ status: "grace_period" })], NOW)?.status,
    "grace_period",
    "grace period",
  );
  assertEqual(
    resolveActiveGrant([grant({ status: "billing_retry" })], NOW)?.status,
    "billing_retry",
    "billing retry",
  );
});

Deno.test("expired, future, revoked, unverified and pending grants do not unlock access", () => {
  const invalidGrants = [
    grant({ expires_at: "2026-12-16T23:59:59.000Z" }),
    grant({ starts_at: "2026-12-18T00:00:00.000Z" }),
    grant({ revoked_at: "2026-12-16T00:00:00.000Z" }),
    grant({ verified_at: null }),
    grant({ status: "pending" }),
  ];
  for (const candidate of invalidGrants) {
    assertEqual(resolveActiveGrant([candidate], NOW), null, "ineligible grant");
  }
});

Deno.test("lifetime entitlement does not require an expiry", () => {
  const lifetime = grant({
    entitlement_type: "PREMIUM_LIFETIME",
    product_key: "drift_premium_lifetime",
    expires_at: null,
  });
  assertEqual(
    resolveActiveGrant([lifetime], NOW)?.entitlement_type,
    "PREMIUM_LIFETIME",
    "lifetime grant",
  );
});

Deno.test("paid yearly access outranks an active free trial", () => {
  const trial = grant({
    entitlement_type: "FREE_TRIAL",
    source_store: "backend",
    product_key: "drift_trial_7d",
    expires_at: "2026-12-18T00:00:00.000Z",
  });
  assertEqual(
    resolveActiveGrant([trial, grant()], NOW)?.entitlement_type,
    "PREMIUM_YEARLY",
    "paid yearly grant",
  );
});

Deno.test("expired trial does not unlock Premium", () => {
  const trial = grant({
    entitlement_type: "FREE_TRIAL",
    source_store: "backend",
    product_key: "drift_trial_7d",
    starts_at: "2026-12-09T00:00:00.000Z",
    expires_at: "2026-12-16T00:00:00.000Z",
  });
  assertEqual(resolveActiveGrant([trial], NOW), null, "expired trial");
});

Deno.test("lifetime outranks yearly and trial grants", () => {
  const trial = grant({
    entitlement_type: "FREE_TRIAL",
    source_store: "backend",
    product_key: "drift_trial_7d",
    expires_at: "2026-12-18T00:00:00.000Z",
  });
  const lifetime = grant({
    entitlement_type: "PREMIUM_LIFETIME",
    product_key: "drift_premium_lifetime",
    expires_at: null,
  });
  assertEqual(
    resolveActiveGrant([trial, grant(), lifetime], NOW)?.entitlement_type,
    "PREMIUM_LIFETIME",
    "highest priority grant",
  );
});
