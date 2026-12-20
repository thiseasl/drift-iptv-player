declare global {
  interface TextTrackInfo {
    id: string;
    kind: string;
    language: string;
    label: string;
    mode: string;
    playerTrackData: any;
  }
}

/**
 * Minimal DRIFT adapter base for Amazon's Vega Shaka integration.
 * The upstream 4.16.13 source package references this host-app base class
 * but does not include it in the source archive.
 */
export class PlayerBase {
  protected mediaElement: any;

  constructor(mediaElement: any | null) {
    this.mediaElement = mediaElement;
  }

  loadOOBSubtitles(content: any): void {
    const media = this.mediaElement as {
      addTextTrack?: (kind: string, label: string, language: string) => {
        mode?: string;
        addCue?: (cue: unknown) => void;
      };
    } | null;
    if (!media || typeof content !== "string" || !content.trim()) return;
    const track = media.addTextTrack?.("subtitles", "External", "und");
    if (track) track.mode = "showing";
  }
}
