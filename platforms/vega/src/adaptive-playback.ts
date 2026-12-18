export type AdaptiveStreamType = "HLS" | "DASH";

export function getAdaptiveStreamType(streamUrl: string): AdaptiveStreamType | null {
  const path = streamUrl.trim().toLowerCase().split(/[?#]/, 1)[0];
  if (path.endsWith(".m3u8")) return "HLS";
  if (path.endsWith(".mpd")) return "DASH";
  return null;
}
