export interface MediaEngine {
  play(url: string): Promise<void>;
  pause(): void;
  resume(): Promise<void>;
  stop(): void;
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
  play(): void;
  pause(): void;
  stop(): void;
}

declare global {
  interface Window {
    webapis?: { avplay?: TizenAvPlayApi };
  }
}

class BrowserMediaEngine implements MediaEngine {
  constructor(private readonly video: HTMLVideoElement) {}

  async play(url: string): Promise<void> {
    this.video.hidden = false;
    this.video.src = url;
    await this.video.play();
  }

  pause(): void {
    this.video.pause();
  }

  async resume(): Promise<void> {
    await this.video.play();
  }

  stop(): void {
    this.video.pause();
    this.video.removeAttribute("src");
    this.video.load();
  }
}

class TizenAvPlayEngine implements MediaEngine {
  constructor(
    private readonly api: TizenAvPlayApi,
    private readonly surface: HTMLElement,
    private readonly onError: (message: string) => void,
  ) {}

  private sessionGeneration = 0;

  play(url: string): Promise<void> {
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
          onerror: (eventType) => {
            const message = `Tizen AVPlay error: ${String(eventType)}`;
            this.onError(message);
            if (!settled) fail(new Error(message));
          },
          onerrormsg: (_eventType, message) => {
            const detail = message || "Tizen AVPlay could not play this stream.";
            this.onError(detail);
            if (!settled) fail(new Error(detail));
          },
        });
        this.api.prepareAsync(
          () => {
            if (generation !== this.sessionGeneration || settled) return;
            try {
              this.api.play();
              settled = true;
              resolve();
            } catch (error) {
              fail(error);
            }
          },
          (error) => fail(new Error(`Tizen AVPlay could not prepare the stream: ${String(error)}`)),
        );
      } catch (error) {
        reject(error);
      }
    });
  }

  pause(): void {
    try { this.api.pause(); } catch { /* Ignore if no prepared session. */ }
  }

  async resume(): Promise<void> {
    this.api.play();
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
): MediaEngine {
  const avplay = window.webapis?.avplay;
  if (avplay) {
    video.hidden = true;
    return new TizenAvPlayEngine(avplay, avPlaySurface, onError);
  }
  avPlaySurface.style.display = "none";
  return new BrowserMediaEngine(video);
}
