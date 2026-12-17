export type ProfileId = "default" | "kids";
export type LibraryCollection = "favourites" | "recent" | "progress";

export function buildProfileLibraryKey(
  collection: LibraryCollection,
  sourceScope: string,
  profileId: ProfileId,
): string {
  if (!sourceScope.trim()) throw new Error("A source scope is required.");
  return `drift:${collection}:${sourceScope}:${profileId}`;
}
