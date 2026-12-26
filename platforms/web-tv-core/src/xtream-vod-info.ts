import { normalizeTrailerUrl } from "./trailer-url.js";

export interface XtreamVodInfo {
  readonly plot: string | null;
  readonly genre: string | null;
  readonly duration: string | null;
  readonly rating: string | null;
  readonly trailerUrl: string | null;
  readonly coverUrl: string | null;
}

const asString = (value: unknown): string =>
  typeof value === "string" || typeof value === "number" ? String(value).trim() : "";

function firstString(...values: unknown[]): string | null {
  for (const value of values) {
    const text = asString(value);
    if (text) return text;
  }
  return null;
}

/**
 * Normalise Xtream get_vod_info payloads. Providers nest metadata under `info`
 * and sometimes repeat trailer fields on `movie_data`.
 */
export function parseXtreamVodInfo(payload: unknown): XtreamVodInfo {
  const root = payload && typeof payload === "object" && !Array.isArray(payload)
    ? payload as Record<string, unknown>
    : {};
  const info = root.info && typeof root.info === "object" && !Array.isArray(root.info)
    ? root.info as Record<string, unknown>
    : {};
  const movieData = root.movie_data && typeof root.movie_data === "object" && !Array.isArray(root.movie_data)
    ? root.movie_data as Record<string, unknown>
    : {};

  return {
    plot: firstString(info.plot, info.description, movieData.plot),
    genre: firstString(info.genre, movieData.genre),
    duration: firstString(info.duration, info.episode_run_time, movieData.duration),
    rating: firstString(info.rating, info.rating_imdb, movieData.rating),
    trailerUrl: normalizeTrailerUrl(firstString(
      info.youtube_trailer,
      info.trailer,
      movieData.youtube_trailer,
      movieData.trailer,
    )),
    coverUrl: firstString(info.movie_image, info.cover_big, info.cover, movieData.stream_icon),
  };
}
