export const MAX_SAVED_SOURCES = 8;

export interface SavedSourceRecord {
  id: string;
  name: string;
  type: "m3u" | "xtream";
  playlistUrl?: string;
  host?: string;
  username?: string;
  xmltvUrl?: string;
  /** Non-secret Windows Credential Manager locator. Passwords are never stored here. */
  accountKey?: string;
}

export function validatedSourceName(raw: string): string | null {
  const name = raw.trim();
  if (!name || name.length > 24) return null;
  return name;
}

export function validatedAccountKey(raw: unknown): string | undefined {
  if (typeof raw !== "string") return undefined;
  const key = raw.trim();
  if (!key || key.length > 200 || /[\\/\0]/.test(key)) return undefined;
  return key;
}

export function parseSavedSources(raw: string | null): SavedSourceRecord[] {
  if (!raw) return [];
  try {
    const value = JSON.parse(raw) as unknown;
    if (!Array.isArray(value)) return [];
    const sources: SavedSourceRecord[] = [];
    const seen = new Set<string>();
    for (const item of value) {
      if (!item || typeof item !== "object") continue;
      const record = item as Partial<SavedSourceRecord>;
      if (typeof record.id !== "string" || !record.id || seen.has(record.id)) continue;
      const name = typeof record.name === "string" ? validatedSourceName(record.name) : null;
      if (!name) continue;
      if (record.type === "m3u" && typeof record.playlistUrl === "string" && record.playlistUrl) {
        sources.push({
          id: record.id,
          name,
          type: "m3u",
          playlistUrl: record.playlistUrl,
          xmltvUrl: typeof record.xmltvUrl === "string" ? record.xmltvUrl : undefined,
        });
      } else if (
        record.type === "xtream"
        && typeof record.host === "string" && record.host
        && typeof record.username === "string" && record.username
      ) {
        sources.push({
          id: record.id,
          name,
          type: "xtream",
          host: record.host,
          username: record.username,
          xmltvUrl: typeof record.xmltvUrl === "string" ? record.xmltvUrl : undefined,
          accountKey: validatedAccountKey(record.accountKey),
        });
      }
      seen.add(record.id);
      if (sources.length >= MAX_SAVED_SOURCES) break;
    }
    return sources;
  } catch {
    return [];
  }
}

export function serializeSavedSources(sources: SavedSourceRecord[]): string {
  return JSON.stringify(sources.slice(0, MAX_SAVED_SOURCES).map((source) => ({
    id: source.id,
    name: source.name,
    type: source.type,
    playlistUrl: source.playlistUrl,
    host: source.host,
    username: source.username,
    xmltvUrl: source.xmltvUrl,
    accountKey: source.accountKey,
  })));
}

export function upsertSavedSource(
  sources: SavedSourceRecord[],
  next: SavedSourceRecord,
): SavedSourceRecord[] {
  const without = sources.filter((source) => source.id !== next.id);
  return [next, ...without].slice(0, MAX_SAVED_SOURCES);
}
