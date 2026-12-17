import type { ContentType, PlaylistChannel } from "./types.js";

interface PendingEntry {
  readonly name: string;
  readonly tvgId: string | null;
  readonly logo: string | null;
  readonly group: string | null;
}

const ATTRIBUTE_PATTERN = /([a-zA-Z0-9_-]+)="([^"]*)"/g;

function nameSeparatorIndex(line: string): number {
  let inQuotes = false;
  for (let index = 0; index < line.length; index += 1) {
    const character = line[index];
    if (character === '"') inQuotes = !inQuotes;
    else if (character === "," && !inQuotes) return index;
  }
  return -1;
}

function parseExtInf(line: string): PendingEntry {
  const commaIndex = nameSeparatorIndex(line);
  const header = commaIndex >= 0 ? line.slice(0, commaIndex) : line;
  const name = commaIndex >= 0 ? line.slice(commaIndex + 1).trim() : "";
  const attributes = new Map<string, string>();

  for (const match of header.matchAll(ATTRIBUTE_PATTERN)) {
    const key = match[1];
    const value = match[2];
    if (key !== undefined && value !== undefined) attributes.set(key, value);
  }

  return {
    name,
    tvgId: nonBlank(attributes.get("tvg-id")),
    logo: nonBlank(attributes.get("tvg-logo")),
    group: nonBlank(attributes.get("group-title")),
  };
}

function nonBlank(value: string | undefined): string | null {
  return value?.trim() ? value : null;
}

function typeFor(streamUrl: string): ContentType {
  // Xtream movie streams use a /movie/ path segment. Match it case-insensitively
  // and inspect the path only: a query parameter or hostname containing "movie"
  // must not accidentally turn a live channel into a VOD entry.
  try {
    const pathSegments = new URL(streamUrl).pathname.split("/").filter(Boolean);
    if (pathSegments.some((segment) => segment.toLocaleLowerCase() === "movie")) return "MOVIE";
    if (pathSegments.some((segment) => segment.toLocaleLowerCase() === "series")) return "SERIES";
    return "TV";
  } catch {
    return "TV";
  }
}

/** Java String.hashCode encoded with Integer.toHexString, using UTF-16 code units. */
export function stableJavaHashHex(value: string): string {
  let hash = 0;
  for (let index = 0; index < value.length; index += 1) {
    hash = (Math.imul(31, hash) + value.charCodeAt(index)) | 0;
  }
  return (hash >>> 0).toString(16);
}

/**
 * Parse an extended M3U playlist using the same ID and attribute rules as DRIFT's
 * Kotlin shared parser. Unknown attributes are ignored; malformed/orphan rows are skipped.
 */
export function parseM3u(content: string): PlaylistChannel[] {
  const channels: PlaylistChannel[] = [];
  const usedIds = new Map<string, number>();
  const allocatedIds = new Set<string>();
  let pending: PendingEntry | null = null;
  let groupFromExtGrp: string | null = null;

  for (const rawLine of content.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line) continue;

    if (line.startsWith("#EXTM3U")) continue;
    if (line.startsWith("#EXTINF")) {
      pending = parseExtInf(line);
      groupFromExtGrp = null;
      continue;
    }
    if (line.startsWith("#EXTGRP:")) {
      groupFromExtGrp = nonBlank(line.slice(line.indexOf(":") + 1));
      continue;
    }
    if (line.startsWith("#")) continue;
    if (pending === null) continue;

    const group = pending.group ?? groupFromExtGrp;
    const baseId = pending.tvgId ?? `${pending.name.toLowerCase()}#${stableJavaHashHex(line)}`;
    let seen = (usedIds.get(baseId) ?? 0) + 1;
    let id = seen === 1 ? baseId : `${baseId}#${seen}`;
    // Explicit provider IDs can collide with suffixes allocated for duplicate IDs
    // (for example, "news#2" after two entries with tvg-id="news"). Keep every
    // generated ID globally unique, matching the Kotlin shared parser.
    while (allocatedIds.has(id)) {
      seen += 1;
      id = `${baseId}#${seen}`;
    }
    allocatedIds.add(id);
    usedIds.set(baseId, seen);

    channels.push({
      id,
      name: pending.name || `Kanaal ${usedIds.size}`,
      logoUrl: pending.logo,
      groupTitle: group,
      streamUrl: line,
      epgChannelId: pending.tvgId,
      type: typeFor(line),
    });

    pending = null;
    groupFromExtGrp = null;
  }

  return channels;
}
