import { UI_LANGUAGE_STORAGE_KEY, normalizeUiLanguage, uiText } from "../../web-tv-core/dist/ui-language.js";
import { getResolvedPlayerHost } from "./host-gate.js";

function mediaLanguage(): string {
  try {
    return normalizeUiLanguage(globalThis.localStorage?.getItem(UI_LANGUAGE_STORAGE_KEY));
  } catch {
    return "en";
  }
}

export type MediaTrackKind = "AUDIO" | "TEXT";

export interface MediaTrack {
  kind: MediaTrackKind;
  index: number;
  label: string;
}

export type AspectRatioMode = "fit" | "fill" | "auto";

export type MediaPlaybackStatus = "buffering" | "ready" | "completed";

export interface MediaEngine {
  play(url: string, startAtSeconds?: number): Promise<void>;
  pause(): void;
  resume(): Promise<void>;
  stop(): void;
  getPositionSeconds(): number;
  getDurationSeconds(): number;
  seekBy(deltaSeconds: number): void;
  getTracks(): MediaTrack[];
  selectTrack(kind: MediaTrackKind, index: number): void;
  setAspectRatio(mode: AspectRatioMode): void;
  setPlaybackRate(rate: number): void;
  seekTo(seconds: number): void;
  addExternalSubtitle(label: string, contents: string): void;
}

interface AvPlayListener {
  onbufferingstart?: () => void;
  onbufferingprogress?: (percent: number) => void;
  onbufferingcomplete?: () => void;
  onstreamcompleted?: () => void;
  onerror?: (eventType: unknown) => void;
  onerrormsg?: (eventType: unknown, errorMessage: string) => void;
}

interface TizenAvPlayApi {
  open(url: string): void;
  close(): void;
  prepareAsync(success: () => void, failure: (error: unknown) => void): void;
  setDisplayRect(x: number, y: number, width: number, height: number): void;
  setListener(listener: AvPlayListener): void;
  getTotalTrackInfo(): Array<{ type?: string; index?: number; extra_info?: string | Record<string, unknown> }>;
  setSelectTrack(type: string, index: number): void;
  setSilentSubtitle(enabled: boolean): void;
  setExternalSubtitlePath?(path: string): void;
  setDisplayMethod(mode: string): void;
  setSpeed?(speed: number): void;
  getCurrentTime(): number;
  getDuration(): number;
  seekTo(milliseconds: number): void;
  play(): void;
  pause(): void;
  stop(): void;
}

declare global {
  interface Window {
    webapis?: { avplay?: TizenAvPlayApi };
    webOSSystem?: {
      onclose?: () => void;
      platformBack?: () => void;
    };
    PalmSystem?: unknown;
  }
}

interface BrowserAudioTrack {
  label?: string;
  language?: string;
  enabled: boolean;
}

interface BrowserAudioTrackList {
  readonly length: number;
  readonly [index: number]: BrowserAudioTrack;
}

type VideoWithAudioTracks = HTMLVideoElement & { audioTracks?: BrowserAudioTrackList };

class BrowserMediaEngine implements MediaEngine {
  private playbackGeneration = 0;
  private cancelResumeWait: (() => void) | null = null;

  constructor(
    protected readonly video: HTMLVideoElement,
    private readonly onStatus: (status: MediaPlaybackStatus) => void,
  ) {
    this.video.addEventListener("waiting", () => this.onStatus("buffering"));
    this.video.addEventListener("playing", () => this.onStatus("ready"));
    this.video.addEventListener("ended", () => this.onStatus("completed"));
  }

  async play(url: string, startAtSeconds = 0): Promise<void> {
    this.cancelResumeWait?.();
    this.cancelResumeWait = null;
    const generation = ++this.playbackGeneration;
    this.video.hidden = false;
    this.video.src = url;
    if (startAtSeconds > 0) {
      await new Promise<void>((resolve, reject) => {
        let timeoutId: number | undefined;
        const cleanup = () => {
          this.video.removeEventListener("loadedmetadata", onLoaded);
          this.video.removeEventListener("error", onError);
          if (timeoutId !== undefined) window.clearTimeout(timeoutId);
          this.cancelResumeWait = null;
        };
        const onLoaded = () => {
          cleanup();
          // Some provider streams expose duration but do not support seeking. Do not
          // turn an optional resume point into a playback failure.
          try {
            const duration = this.video.duration;
            if (!Number.isFinite(duration) || startAtSeconds < duration) {
              this.video.currentTime = startAtSeconds;
            }
          } catch {
            // Fall back to the beginning when the browser rejects the seek.
          }
          resolve();
        };
        const onError = () => {
          cleanup();
          reject(new Error(uiText(mediaLanguage(), "metadataLoadFailed")));
        };
        this.cancelResumeWait = () => {
          cleanup();
          resolve();
        };
        this.video.addEventListener("loadedmetadata", onLoaded, { once: true });
        this.video.addEventListener("error", onError, { once: true });
        timeoutId = window.setTimeout(() => {
          cleanup();
          // Resume is best-effort: if metadata never arrives, start at the beginning
          // rather than leaving the playback request pending forever.
          resolve();
        }, 15_000);
      });
    }
    if (generation !== this.playbackGeneration) return;
    try {
      await this.video.play();
    } catch (error) {
      // Changing streams can abort an earlier play() promise. That cancellation belongs
      // to the stale session and must not surface as an error for the newly selected item.
      if (generation !== this.playbackGeneration) return;
      throw error;
    }
  }

  pause(): void {
    this.video.pause();
  }

  async resume(): Promise<void> {
    await this.video.play();
  }

  stop(): void {
    this.playbackGeneration += 1;
    this.cancelResumeWait?.();
    this.cancelResumeWait = null;
    this.video.pause();
    this.video.removeAttribute("src");
    this.video.load();
  }

  getPositionSeconds(): number { return Number.isFinite(this.video.currentTime) ? this.video.currentTime : 0; }
  getDurationSeconds(): number { return Number.isFinite(this.video.duration) ? this.video.duration : 0; }

  seekBy(deltaSeconds: number): void {
    const duration = this.getDurationSeconds();
    const next = Math.max(0, this.getPositionSeconds() + deltaSeconds);
    this.video.currentTime = duration > 0 ? Math.min(next, duration) : next;
  }

  getTracks(): MediaTrack[] {
    const tracks: MediaTrack[] = [];
    const audioTracks = (this.video as VideoWithAudioTracks).audioTracks;
    if (audioTracks) {
      for (let index = 0; index < audioTracks.length; index += 1) {
        const track = audioTracks[index];
        if (!track) continue;
        const label = track.label?.trim() || track.language?.trim() || `Audio track ${index + 1}`;
        tracks.push({ kind: "AUDIO", index, label });
      }
    }

    for (let index = 0; index < this.video.textTracks.length; index += 1) {
      const track = this.video.textTracks[index];
      if (!track || (track.kind !== "subtitles" && track.kind !== "captions")) continue;
      const label = track.label?.trim() || track.language?.trim() || `Subtitle track ${index + 1}`;
      tracks.push({ kind: "TEXT", index, label });
    }
    return tracks;
  }

  selectTrack(kind: MediaTrackKind, index: number): void {
    if (kind === "AUDIO") {
      const audioTracks = (this.video as VideoWithAudioTracks).audioTracks;
      if (!audioTracks) throw new Error(uiText(mediaLanguage(), "noAudioTrackApi"));
      if (index >= audioTracks.length) throw new Error(uiText(mediaLanguage(), "audioTrackGone"));
      for (let trackIndex = 0; trackIndex < audioTracks.length; trackIndex += 1) {
        const track = audioTracks[trackIndex];
        if (track) track.enabled = index >= 0 && trackIndex === index;
      }
      return;
    }

    if (index >= this.video.textTracks.length) throw new Error(uiText(mediaLanguage(), "subtitleTrackGone"));
    for (let trackIndex = 0; trackIndex < this.video.textTracks.length; trackIndex += 1) {
      const track = this.video.textTracks[trackIndex];
      if (!track) continue;
      const isSubtitle = track.kind === "subtitles" || track.kind === "captions";
      track.mode = isSubtitle && index >= 0 && trackIndex === index ? "showing" : "disabled";
    }
  }

  setAspectRatio(mode: AspectRatioMode): void {
    this.video.style.objectFit = mode === "fill" ? "fill" : mode === "auto" ? "contain" : "contain";
  }

  setPlaybackRate(rate: number): void {
    if (!Number.isFinite(rate) || rate <= 0) return;
    this.video.playbackRate = rate;
  }

  seekTo(seconds: number): void {
    const duration = this.getDurationSeconds();
    const next = Math.max(0, seconds);
    this.video.currentTime = duration > 0 ? Math.min(next, duration) : next;
  }

  addExternalSubtitle(label: string, contents: string): void {
    const vtt = subtitleFileToVtt(contents);
    const blob = new Blob([vtt], { type: "text/vtt" });
    const url = URL.createObjectURL(blob);
    const track = document.createElement("track");
    track.kind = "subtitles";
    track.label = label;
    track.srclang = "und";
    track.src = url;
    track.default = true;
    this.video.appendChild(track);
    const enable = () => {
      const last = this.video.textTracks[this.video.textTracks.length - 1];
      if (last) last.mode = "showing";
    };
    track.addEventListener("load", enable, { once: true });
    window.setTimeout(enable, 250);
  }
}

export function subtitleFileToVtt(contents: string): string {
  const normalized = contents.replace(/^\uFEFF/, "").replace(/\r\n/g, "\n").replace(/\r/g, "\n").trim();
  if (normalized.startsWith("WEBVTT")) return normalized;
  const body = normalized.replace(/(\d{2}:\d{2}:\d{2}),(\d{3})/g, "$1.$2");
  return `WEBVTT\n\n${body}\n`;
}

function isWebOsRuntime(): boolean {
  return Boolean(window.webOSSystem || window.PalmSystem);
}

class WebOsMediaEngine extends BrowserMediaEngine {
  constructor(
    video: HTMLVideoElement,
    onStatus: (status: MediaPlaybackStatus) => void,
    private readonly onError: (message: string) => void,
  ) {
    super(video, onStatus);
    video.setAttribute("playsinline", "true");
    video.setAttribute("webkit-playsinline", "true");
    video.addEventListener("error", () => {
      const mediaError = video.error;
      const code = mediaError?.code;
      const language = mediaLanguage();
      const message = code === MediaError.MEDIA_ERR_SRC_NOT_SUPPORTED
        ? uiText(language, "webosFormatUnsupported")
        : code === MediaError.MEDIA_ERR_NETWORK
          ? uiText(language, "webosNetworkLost")
          : uiText(language, "webosPlaybackFailed");
      onError(message);
    });
    const closeHandler = () => {
      try { video.pause(); } catch { /* The surface may already be released. */ }
    };
    if (window.webOSSystem) {
      window.webOSSystem.onclose = closeHandler;
    }
    document.addEventListener("webOSRelaunch", closeHandler);
  }

  override setAspectRatio(mode: AspectRatioMode): void {
    this.video.style.objectFit = mode === "fill" ? "fill" : "contain";
    this.video.style.width = "100%";
    this.video.style.height = "100%";
  }
}

class TizenAvPlayEngine implements MediaEngine {
  constructor(
    private readonly api: TizenAvPlayApi,
    private readonly surface: HTMLElement,
    private readonly onError: (message: string) => void,
    private readonly onStatus: (status: MediaPlaybackStatus) => void,
  ) {}

  private sessionGeneration = 0;

  play(url: string, startAtSeconds = 0): Promise<void> {
    const generation = ++this.sessionGeneration;
    return new Promise((resolve, reject) => {
      let settled = false;
      const fail = (error: unknown) => {
        if (settled || generation !== this.sessionGeneration) return;
        settled = true;
        try { this.api.stop(); } catch { /* AVPlay may not have started. */ }
        try { this.api.close(); } catch { /* AVPlay may already be closed. */ }
        this.surface.style.display = "none";
        reject(error);
      };
      try {
        try { this.api.stop(); } catch { /* No previous AVPlay session. */ }
        try { this.api.close(); } catch { /* AVPlay may not be open yet. */ }

        this.surface.style.display = "block";
        this.surface.style.position = "absolute";
        this.surface.style.zIndex = "1";
        this.surface.style.left = "0";
        this.surface.style.top = "100px";
        this.surface.style.width = "100%";
        this.surface.style.height = "calc(100% - 100px)";

        // Samsung's AVPlay display rectangle always uses a 1920x1080 coordinate space.
        const viewportWidth = document.documentElement.clientWidth || 1920;
        const scale = 1920 / viewportWidth;
        const top = Math.round(100 * scale);
        const height = Math.max(1, 1080 - top);

        this.api.open(url);
        this.api.setDisplayRect(0, top, 1920, height);
        this.api.setListener({
          onbufferingstart: () => this.onStatus("buffering"),
          onbufferingcomplete: () => this.onStatus("ready"),
          onstreamcompleted: () => this.onStatus("completed"),
          onerror: (eventType) => {
            const message = uiText(mediaLanguage(), "avplayError", { detail: String(eventType) });
            this.onError(message);
            if (!settled) {
              fail(new Error(message));
            } else if (generation === this.sessionGeneration) {
              // AVPlay can report a runtime failure after prepareAsync resolved.
              // Tear down the active session so the surface and decoder are released.
              this.stop();
            }
          },
          onerrormsg: (_eventType, message) => {
            const detail = message || uiText(mediaLanguage(), "avplayPlaybackFailed");
            this.onError(detail);
            if (!settled) {
              fail(new Error(detail));
            } else if (generation === this.sessionGeneration) {
              this.stop();
            }
          },
        });
        this.api.prepareAsync(
          () => {
            if (generation !== this.sessionGeneration || settled) return;
            try {
              if (Number.isFinite(startAtSeconds) && startAtSeconds > 0) {
                try {
                  this.api.seekTo(Math.round(startAtSeconds * 1000));
                } catch {
                  // Seeking is optional; unsupported provider streams still start from the beginning.
                }
              }
              this.api.play();
              settled = true;
              resolve();
            } catch (error) {
              fail(error);
            }
          },
          (error) => fail(new Error(uiText(mediaLanguage(), "avplayPrepareFailed", { detail: String(error) }))),
        );
      } catch (error) {
        fail(error);
      }
    });
  }

  pause(): void {
    try { this.api.pause(); } catch { /* Ignore if no prepared session. */ }
  }

  async resume(): Promise<void> {
    this.api.play();
  }

  getTracks(): MediaTrack[] {
    try {
      return this.api.getTotalTrackInfo()
        .filter((track) => (track.type === "AUDIO" || track.type === "TEXT") && Number.isInteger(track.index))
        .map((track) => {
          let details: Record<string, unknown> = {};
          if (typeof track.extra_info === "string") {
            try { details = JSON.parse(track.extra_info) as Record<string, unknown>; } catch { /* Optional metadata. */ }
          } else if (track.extra_info) {
            details = track.extra_info;
          }
          const languageValue = details.track_lang ?? details.language;
          const codecValue = details.codec ?? details.fourCC;
          const language = typeof languageValue === "string" ? languageValue : "";
          const codec = typeof codecValue === "string" ? codecValue : "";
          const kind = track.type as MediaTrackKind;
          const languagePack = mediaLanguage();
          const kindLabel = kind === "AUDIO" ? uiText(languagePack, "audioTrackLabel") : uiText(languagePack, "subtitleTrackLabel");
          const label = [kindLabel, language, codec].filter(Boolean).join(" · ");
          return { kind, index: track.index as number, label: label || uiText(languagePack, "trackFallback", { kind: kindLabel, index: track.index as number }) };
        });
    } catch {
      return [];
    }
  }

  selectTrack(kind: MediaTrackKind, index: number): void {
    if (kind === "TEXT" && index < 0) {
      this.api.setSilentSubtitle(true);
      return;
    }
    if (kind === "TEXT") this.api.setSilentSubtitle(false);
    this.api.setSelectTrack(kind, index);
  }

  setAspectRatio(mode: AspectRatioMode): void {
    const displayMode = mode === "fill"
      ? "PLAYER_DISPLAY_MODE_FULL_SCREEN"
      : mode === "auto"
        ? "PLAYER_DISPLAY_MODE_AUTO_ASPECT_RATIO"
        : "PLAYER_DISPLAY_MODE_LETTER_BOX";
    this.api.setDisplayMethod(displayMode);
  }

  getPositionSeconds(): number {
    try { return Math.max(0, this.api.getCurrentTime() / 1000); } catch { return 0; }
  }

  getDurationSeconds(): number {
    try { return Math.max(0, this.api.getDuration() / 1000); } catch { return 0; }
  }

  seekBy(deltaSeconds: number): void {
    this.seekTo(this.getPositionSeconds() + deltaSeconds);
  }

  seekTo(seconds: number): void {
    const duration = this.getDurationSeconds();
    const next = Math.max(0, seconds);
    const target = duration > 0 ? Math.min(next, duration) : next;
    this.api.seekTo(Math.round(target * 1000));
  }

  addExternalSubtitle(label: string, contents: string): void {
    if (typeof this.api.setExternalSubtitlePath !== "function") {
      throw new Error(uiText(mediaLanguage(), "avplayNoExternalSubs"));
    }
    const blob = new Blob([subtitleFileToVtt(contents)], { type: "text/vtt" });
    const url = URL.createObjectURL(blob);
    this.api.setExternalSubtitlePath(url);
    this.api.setSilentSubtitle(false);
    void label;
  }

  setPlaybackRate(rate: number): void {
    if (!Number.isFinite(rate) || rate <= 0) return;
    const api = this.api as TizenAvPlayApi & { setSpeed?: (speed: number) => void };
    if (typeof api.setSpeed === "function") api.setSpeed(rate);
  }

  stop(): void {
    // Invalidate pending prepareAsync callbacks so a stopped session cannot start later.
    this.sessionGeneration += 1;
    try { this.api.stop(); } catch { /* Ignore if no active session. */ }
    try { this.api.close(); } catch { /* Ignore if already closed. */ }
    this.surface.style.display = "none";
  }
}

export function createMediaEngine(
  video: HTMLVideoElement,
  avPlaySurface: HTMLElement,
  onError: (message: string) => void,
  onStatus: (status: MediaPlaybackStatus) => void = () => undefined,
): MediaEngine {
  const avplay = window.webapis?.avplay;
  if (avplay) {
    video.hidden = true;
    return new TizenAvPlayEngine(avplay, avPlaySurface, onError, onStatus);
  }
  avPlaySurface.style.display = "none";
  if (isWebOsRuntime()) {
    return new WebOsMediaEngine(video, onStatus, onError);
  }
  const hostname = window.location?.hostname?.toLowerCase() ?? "";
  const windowsShell = (window as Window & { chrome?: { webview?: unknown } }).chrome?.webview;
  if (windowsShell && hostname === "drift.local") {
    return new BrowserMediaEngine(video, onStatus);
  }
  const htmlTvHost = getResolvedPlayerHost();
  if (htmlTvHost === "vidaa" || htmlTvHost === "whale" || htmlTvHost === "titan") {
    return new BrowserMediaEngine(video, onStatus);
  }
  throw new Error(uiText(mediaLanguage(), "playbackInstalledOnly"));
}
