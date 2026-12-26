export interface DriftPlaybackEntitlement {
  active: boolean;
  type?: string | null;
  expiresAt?: string | null;
}

/**
 * Playback is gated only after a client has a verified entitlement snapshot.
 * Unconfigured builds cannot check entitlement, so they keep local playback.
 * Playlists are never deleted by this check.
 */
export function playbackAllowed(options: {
  licensingConfigured: boolean;
  entitlement: DriftPlaybackEntitlement | null | undefined;
  nowMs?: number;
}): boolean {
  if (!options.licensingConfigured) return true;
  const entitlement = options.entitlement;
  if (!entitlement) return true;
  if (!entitlement.active) return false;
  if (entitlement.expiresAt) {
    const expiry = Date.parse(entitlement.expiresAt);
    if (Number.isFinite(expiry) && expiry <= (options.nowMs ?? Date.now())) {
      return false;
    }
  }
  return true;
}

export function entitlementRequiresActivation(options: {
  licensingConfigured: boolean;
  entitlement: DriftPlaybackEntitlement | null | undefined;
  nowMs?: number;
}): boolean {
  return !playbackAllowed(options);
}
