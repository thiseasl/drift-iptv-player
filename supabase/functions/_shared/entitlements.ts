export type Grant = {
  entitlement_type: "FREE_TRIAL" | "PREMIUM_YEARLY" | "PREMIUM_LIFETIME";
  status:
    | "pending"
    | "active"
    | "grace_period"
    | "billing_retry"
    | "expired"
    | "refunded"
    | "revoked";
  source_store: string;
  product_key: string;
  starts_at: string;
  expires_at: string | null;
  verified_at: string | null;
  revoked_at: string | null;
};

const ENTITLEMENT_PRIORITY = {
  PREMIUM_LIFETIME: 3,
  PREMIUM_YEARLY: 2,
  FREE_TRIAL: 1,
} as const;

/**
 * Resolve the highest-priority verified grant that currently authorizes access.
 * Store verification sets grace_period/billing_retry only while access remains
 * valid; the recorded expiry still bounds those states. Revoked and unverified
 * grants never unlock Premium.
 */
export function resolveActiveGrant(
  grants: Grant[],
  nowMs: number,
): Grant | null {
  const eligible = grants.filter((grant) => {
    if (
      !["active", "grace_period", "billing_retry"].includes(grant.status)
    ) return false;
    if (grant.revoked_at !== null) return false;

    const startsAt = Date.parse(grant.starts_at);
    const verifiedAt = grant.verified_at === null
      ? Number.NaN
      : Date.parse(grant.verified_at);
    if (
      !Number.isFinite(startsAt) ||
      startsAt > nowMs ||
      !Number.isFinite(verifiedAt) ||
      verifiedAt > nowMs
    ) {
      return false;
    }

    if (
      grant.entitlement_type === "PREMIUM_LIFETIME" &&
      grant.expires_at === null
    ) return true;
    if (grant.expires_at === null) return false;

    const expiresAt = Date.parse(grant.expires_at);
    return Number.isFinite(expiresAt) && expiresAt > nowMs;
  });

  eligible.sort((left, right) =>
    ENTITLEMENT_PRIORITY[right.entitlement_type] -
      ENTITLEMENT_PRIORITY[left.entitlement_type] ||
    Date.parse(right.starts_at) - Date.parse(left.starts_at)
  );
  return eligible[0] ?? null;
}
