import { MAX_SAVED_SOURCES, validatedSourceName, type SavedSourceRecord } from "./saved-sources.js";

export const SOURCE_BACKUP_FORMAT = "drift-source-backup";
export const SOURCE_BACKUP_VERSION = 1;

export interface SourceBackupRecord {
  name: string;
  type: "m3u" | "xtream";
  playlistUrl?: string;
  host?: string;
  username?: string;
  xmltvUrl?: string;
}

export interface SourceBackupDocument {
  format: typeof SOURCE_BACKUP_FORMAT;
  version: typeof SOURCE_BACKUP_VERSION;
  sources: SourceBackupRecord[];
}

function optionalUrl(raw: unknown): string | undefined {
  if (typeof raw !== "string") return undefined;
  const value = raw.trim();
  return value ? value : undefined;
}

function toBackupRecord(source: SavedSourceRecord | SourceBackupRecord): SourceBackupRecord | null {
  const name = validatedSourceName(source.name);
  if (!name) return null;
  if (source.type === "m3u") {
    const playlistUrl = optionalUrl(source.playlistUrl);
    if (!playlistUrl) return null;
    return {
      name,
      type: "m3u",
      playlistUrl,
      xmltvUrl: optionalUrl(source.xmltvUrl),
    };
  }
  if (source.type === "xtream") {
    const host = optionalUrl(source.host);
    const username = typeof source.username === "string" ? source.username.trim() : "";
    if (!host || !username) return null;
    return {
      name,
      type: "xtream",
      host,
      username,
      xmltvUrl: optionalUrl(source.xmltvUrl),
    };
  }
  return null;
}

/** Serialises non-secret playlist locations. Passwords and account keys are never included. */
export function serializeSourceBackup(sources: Array<SavedSourceRecord | SourceBackupRecord>): string {
  const records: SourceBackupRecord[] = [];
  for (const source of sources) {
    const record = toBackupRecord(source);
    if (record) records.push(record);
    if (records.length >= MAX_SAVED_SOURCES) break;
  }
  const document: SourceBackupDocument = {
    format: SOURCE_BACKUP_FORMAT,
    version: SOURCE_BACKUP_VERSION,
    sources: records,
  };
  return JSON.stringify(document, null, 2);
}

export function parseSourceBackup(raw: string): SourceBackupRecord[] {
  try {
    const value = JSON.parse(raw) as unknown;
    if (!value || typeof value !== "object") return [];
    const document = value as Partial<SourceBackupDocument>;
    if (document.format !== SOURCE_BACKUP_FORMAT || document.version !== SOURCE_BACKUP_VERSION) return [];
    if (!Array.isArray(document.sources)) return [];
    const sources: SourceBackupRecord[] = [];
    for (const item of document.sources) {
      if (!item || typeof item !== "object") continue;
      const record = toBackupRecord(item as SourceBackupRecord);
      if (record) sources.push(record);
      if (sources.length >= MAX_SAVED_SOURCES) break;
    }
    return sources;
  } catch {
    return [];
  }
}
