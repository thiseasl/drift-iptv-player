export type ProfileId = string;
export type LibraryCollection = "favourites" | "recent" | "progress";

export function isValidProfileId(profileId: string): boolean {
  return /^[A-Za-z0-9._-]{1,64}$/.test(profileId);
}

export function buildProfileLibraryKey(
  collection: LibraryCollection,
  sourceScope: string,
  profileId: ProfileId,
): string {
  if (!sourceScope.trim()) throw new Error("A source scope is required.");
  if (!isValidProfileId(profileId)) throw new Error("A valid profile ID is required.");
  return `drift:${collection}:${sourceScope}:${profileId}`;
}
