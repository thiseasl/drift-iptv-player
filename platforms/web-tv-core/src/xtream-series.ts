export interface XtreamEpisode {
  readonly id: string;
  readonly title: string;
  readonly season: string;
  readonly episodeNumber: string;
  readonly containerExtension: string;
}

type EpisodeRow = {
  id?: unknown;
  episode_id?: unknown;
  title?: unknown;
  name?: unknown;
  season?: unknown;
  episode_num?: unknown;
  container_extension?: unknown;
};

const asString = (value: unknown): string =>
  typeof value === "string" || typeof value === "number" ? String(value) : "";

/**
 * Normalise the inconsistent get_series_info episode payloads returned by Xtream
 * servers. Most providers return an object keyed by season; some return a flat
 * array. Invalid rows are ignored rather than making an otherwise usable series fail.
 */
export function parseXtreamSeriesEpisodes(payload: unknown): XtreamEpisode[] {
  if (!payload || typeof payload !== "object" || Array.isArray(payload)) return [];
  const raw = (payload as { episodes?: unknown }).episodes;
  const groups: Array<[string, unknown[]]> = [];

  if (Array.isArray(raw)) {
    groups.push(["1", raw]);
  } else if (raw && typeof raw === "object") {
    for (const [season, rows] of Object.entries(raw)) {
      if (Array.isArray(rows)) groups.push([season, rows]);
    }
  } else {
    return [];
  }

  return groups.flatMap(([season, rows]) =>
    rows.flatMap((value) => {
      if (!value || typeof value !== "object" || Array.isArray(value)) return [];
      const row = value as EpisodeRow;
      const id = asString(row.id ?? row.episode_id).trim();
      if (!id) return [];
      return [{
        id,
        title: asString(row.title ?? row.name).trim() || `Episode ${asString(row.episode_num) || id}`,
        season: asString(row.season).trim() || season,
        episodeNumber: asString(row.episode_num).trim(),
        containerExtension: asString(row.container_extension).trim() || "mp4",
      }];
    }),
  ).sort((a, b) =>
    Number(a.season) - Number(b.season) ||
    Number(a.episodeNumber || 0) - Number(b.episodeNumber || 0),
  );
}
