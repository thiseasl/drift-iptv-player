import { isValidProfileId } from "./profile-library.js";

export const MAX_PROFILES = 8;
export const MAX_PROFILE_NAME_LENGTH = 24;

export interface TvProfile {
  id: string;
  name: string;
  kids: boolean;
}

export const DEFAULT_PROFILE: TvProfile = { id: "default", name: "Default", kids: false };
export const LEGACY_KIDS_PROFILE: TvProfile = { id: "kids", name: "Kids Mode", kids: true };

export function validatedProfileName(raw: string): string | null {
  const name = raw.trim();
  if (!name || name.length > MAX_PROFILE_NAME_LENGTH) return null;
  return name;
}

export function createProfileId(): string {
  const bytes = new Uint8Array(8);
  if (!globalThis.crypto?.getRandomValues) {
    throw new Error("A secure random source is required to create a profile.");
  }
  crypto.getRandomValues(bytes);
  return `p${Array.from(bytes, (byte) => byte.toString(16).padStart(2, "0")).join("")}`;
}

export function parseProfileList(raw: string | null): TvProfile[] {
  if (!raw) return [DEFAULT_PROFILE];
  try {
    const value = JSON.parse(raw) as unknown;
    if (!Array.isArray(value)) return [DEFAULT_PROFILE];
    const profiles: TvProfile[] = [];
    const seen = new Set<string>();
    for (const item of value) {
      if (!item || typeof item !== "object") continue;
      const record = item as Partial<TvProfile>;
      if (typeof record.id !== "string" || !isValidProfileId(record.id) || seen.has(record.id)) continue;
      const name = typeof record.name === "string" ? validatedProfileName(record.name) : null;
      if (!name) continue;
      profiles.push({ id: record.id, name, kids: record.kids === true || record.id === "kids" });
      seen.add(record.id);
      if (profiles.length >= MAX_PROFILES) break;
    }
    if (!profiles.some((profile) => profile.id === DEFAULT_PROFILE.id)) {
      profiles.unshift(DEFAULT_PROFILE);
    }
    return profiles.slice(0, MAX_PROFILES);
  } catch {
    return [DEFAULT_PROFILE];
  }
}

export function migrateLegacyProfiles(activeProfileId: string | null, stored: TvProfile[]): TvProfile[] {
  const profiles = stored.length ? stored : [DEFAULT_PROFILE];
  if (activeProfileId === "kids" && !profiles.some((profile) => profile.id === "kids")) {
    if (profiles.length < MAX_PROFILES) return [...profiles, LEGACY_KIDS_PROFILE];
  }
  return profiles;
}

export function serializeProfileList(profiles: TvProfile[]): string {
  return JSON.stringify(profiles.slice(0, MAX_PROFILES));
}

export function findProfile(profiles: TvProfile[], profileId: string): TvProfile | undefined {
  return profiles.find((profile) => profile.id === profileId);
}

export function isKidsProfile(profiles: TvProfile[], profileId: string): boolean {
  return findProfile(profiles, profileId)?.kids === true || profileId === "kids";
}
