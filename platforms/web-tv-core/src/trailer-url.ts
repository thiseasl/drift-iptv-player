const PLACEHOLDERS = new Set(["n/a", "na", "none", "null", "undefined", "0", "-"]);

/**
 * Accepts only a real http(s) trailer URL, or an 11-character YouTube id.
 * Empty and placeholder values return null so the UI can omit Trailer.
 */
export function normalizeTrailerUrl(raw: string | null | undefined): string | null {
  if (typeof raw !== "string") return null;
  let value = raw.trim();
  if (!value) return null;
  if (PLACEHOLDERS.has(value.toLowerCase())) return null;
  if (/^[A-Za-z0-9_-]{11}$/.test(value)) {
    value = `https://www.youtube.com/watch?v=${value}`;
  }
  try {
    const url = new URL(value);
    if (url.protocol !== "http:" && url.protocol !== "https:") return null;
    if (!url.hostname) return null;
    return url.toString();
  } catch {
    return null;
  }
}
