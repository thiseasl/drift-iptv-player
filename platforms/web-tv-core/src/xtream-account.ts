export interface XtreamAccountStatus {
  readonly authenticated: boolean;
  readonly status: string | null;
  readonly expiresAtMs: number | null;
  readonly expired: boolean;
}

function asRecord(value: unknown): Record<string, unknown> | null {
  return value && typeof value === "object" && !Array.isArray(value)
    ? value as Record<string, unknown>
    : null;
}

function asText(value: unknown): string | null {
  if (typeof value === "string" && value.trim()) return value.trim();
  if (typeof value === "number" && Number.isFinite(value)) return String(value);
  return null;
}

/** Parse Xtream `user_info` so clients can reject invalid or expired accounts. */
export function parseXtreamAccountStatus(payload: unknown, nowMs = Date.now()): XtreamAccountStatus {
  const root = asRecord(payload);
  const userInfo = asRecord(root?.user_info) ?? root;
  const authValue = asText(userInfo?.auth);
  const authenticated = authValue === "1" || authValue?.toLowerCase() === "true";
  const status = asText(userInfo?.status);
  const expiryRaw = asText(userInfo?.exp_date);
  const expirySeconds = expiryRaw && /^\d+$/.test(expiryRaw) ? Number(expiryRaw) : null;
  const expiresAtMs = expirySeconds && expirySeconds > 0 ? expirySeconds * 1000 : null;
  const expired = Boolean(
    (status && /expired|disabled|banned/i.test(status))
    || (expiresAtMs !== null && expiresAtMs <= nowMs),
  );
  return { authenticated, status, expiresAtMs, expired };
}

export function xtreamAccountError(status: XtreamAccountStatus): string | null {
  if (!status.authenticated) return "The Xtream username or password was rejected.";
  if (status.expired) return "This Xtream account has expired. Renew it with your provider, then reconnect.";
  return null;
}
