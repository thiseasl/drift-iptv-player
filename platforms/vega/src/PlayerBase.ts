import type { HTMLMediaElement } from "@amazon-devices/react-native-w3cmedia";

declare global {
  interface TextTrackInfo {
    id: string;
    kind: string;
    language: string;
    label: string;
    mode: string;
    playerTrackData: {
      type: "native" | "shaka";
      track: any;
    };
  }
}

/**
 * Minimal DRIFT adapter base for Amazon's Vega Shaka integration.
 * The upstream 4.16.13 source package references this host-app base class
 * but does not include it in the source archive.
 */
export class PlayerBase {
  protected mediaElement: HTMLMediaElement | null;

  constructor(mediaElement: HTMLMediaElement | null) {
    this.mediaElement = mediaElement;
  }

  loadOOBSubtitles(_content: any): void {
    // External subtitle tracks are not yet exposed by DRIFT's Vega UI.
  }
}
