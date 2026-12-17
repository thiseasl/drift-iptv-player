export type PlaybackErrorKind =
  | "network"
  | "timeout"
  | "http"
  | "unsupported"
  | "unknown";

export interface BoundedRetryPolicy {
  readonly maxAttempts: number;
  readonly baseDelayMs: number;
  readonly maxDelayMs: number;
}

export const DEFAULT_PLAYBACK_RETRY_POLICY: BoundedRetryPolicy = {
  maxAttempts: 3,
  baseDelayMs: 1_000,
  maxDelayMs: 8_000,
};

export function classifyPlaybackError(error: unknown): PlaybackErrorKind {
  if (error instanceof DOMException) {
    const name = error.name.toLowerCase();
    if (name === "aborterror" || name === "timeouterror") return "timeout";
    if (name === "networkerror") return "network";
  }
  if (error instanceof Error) {
    const name = error.name.toLowerCase();
    const message = error.message.toLowerCase();
    if (name.includes("network") || message.includes("network")
      || message.includes("failed to fetch")) return "network";
    if (message.includes("timeout") || message.includes("timed out")) return "timeout";
    if (name.includes("not supported") || message.includes("not supported")
      || message.includes("unsupported codec")) return "unsupported";
  }
  if (typeof error === "object" && error !== null && "status" in error) {
    const status = Number((error as { status: unknown }).status);
    if (status === 408 || status === 429 || status >= 500) return "http";
  }
  if (typeof error === "string") {
    const message = error.toLowerCase();
    if (message.includes("timeout") || message.includes("timed out")) return "timeout";
    if (message.includes("network") || message.includes("offline")) return "network";
    if (message.includes("unsupported") || message.includes("codec")) return "unsupported";
  }
  return "unknown";
}

export function shouldRetryPlayback(error: unknown): boolean {
  const kind = classifyPlaybackError(error);
  return kind === "network" || kind === "timeout" || kind === "http";
}

export function playbackRetryDelayMs(attempt: number, policy: BoundedRetryPolicy = DEFAULT_PLAYBACK_RETRY_POLICY): number {
  if (!Number.isInteger(attempt) || attempt < 1) return 0;
  const exponent = Math.min(attempt - 1, 30);
  return Math.min(policy.maxDelayMs, policy.baseDelayMs * (2 ** exponent));
}

export function canRetryPlayback(attempt: number, policy: BoundedRetryPolicy = DEFAULT_PLAYBACK_RETRY_POLICY): boolean {
  return Number.isInteger(attempt) && attempt >= 0 && attempt < policy.maxAttempts;
}
