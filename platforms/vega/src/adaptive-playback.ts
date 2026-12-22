export type AdaptiveStreamType = "HLS" | "DASH";

const PROGRESSIVE_EXTENSIONS = [".mp4", ".m4v", ".mov", ".mkv", ".webm", ".ts", ".m2ts"];

function streamPath(streamUrl: string): string {
  return streamUrl.trim().toLowerCase().split(/[?#]/, 1)[0];
}

function streamQuery(streamUrl: string): string {
  const trimmed = streamUrl.trim().toLowerCase();
  const queryIndex = trimmed.indexOf("?");
  if (queryIndex < 0) return "";
  return trimmed.slice(queryIndex + 1).split("#", 1)[0];
}

function queryHasAdaptiveHint(query: string, values: string[]): boolean {
  if (!query) return false;
  const params = new URLSearchParams(query);
  for (const key of ["output", "type", "format", "protocol", "container", "ext"]) {
    const value = params.get(key);
    if (value && values.includes(value)) return true;
  }
  return values.some((value) => query.includes(value));
}

export function getAdaptiveStreamType(streamUrl: string): AdaptiveStreamType | null {
  const path = streamPath(streamUrl);
  const query = streamQuery(streamUrl);
  if (path.endsWith(".m3u8") || path.endsWith(".m3u")) return "HLS";
  if (path.endsWith(".mpd")) return "DASH";
  if (path.includes("/hls/") || queryHasAdaptiveHint(query, ["m3u8", "hls"])) return "HLS";
  if (path.includes("/dash/") || queryHasAdaptiveHint(query, ["mpd", "dash"])) return "DASH";
  return null;
}

export function isProgressiveStreamUrl(streamUrl: string): boolean {
  const path = streamPath(streamUrl);
  return PROGRESSIVE_EXTENSIONS.some((extension) => path.endsWith(extension));
}

export function sniffAdaptiveManifest(sample: string, contentType = ""): AdaptiveStreamType | null {
  const type = contentType.toLowerCase();
  if (type.includes("mpegurl") || type.includes("m3u8")) return "HLS";
  if (type.includes("dash+xml") || type.includes("mpd")) return "DASH";
  const text = sample.replace(/^\uFEFF/, "").trimStart();
  if (text.startsWith("#EXTM3U")) return "HLS";
  if (/<MPD[\s>]/i.test(text)) return "DASH";
  return null;
}

export async function resolveAdaptiveStreamType(
  streamUrl: string,
  fetchImpl: typeof fetch = fetch,
): Promise<AdaptiveStreamType | null> {
  const hinted = getAdaptiveStreamType(streamUrl);
  if (hinted) return hinted;
  if (isProgressiveStreamUrl(streamUrl)) return null;
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 8000);
  try {
    const response = await fetchImpl(streamUrl, {
      method: "GET",
      headers: { Range: "bytes=0-2047" },
      signal: controller.signal,
    });
    const sample = (await response.text()).slice(0, 2048);
    return sniffAdaptiveManifest(sample, response.headers.get("content-type") ?? "");
  } catch {
    return null;
  } finally {
    clearTimeout(timeout);
  }
}
