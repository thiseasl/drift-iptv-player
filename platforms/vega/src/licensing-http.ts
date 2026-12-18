export type JsonRequestHeaders = Record<string, string>;

type JsonError = {
  error?: string;
  message?: string;
  msg?: string;
};

/**
 * POST JSON with a bounded network and response-body lifetime.
 * The fetch implementation is injectable so timeout and error handling stay testable
 * without real provider or Supabase accounts.
 */
export async function postJson<T>(
  url: string,
  payload: unknown,
  headers: JsonRequestHeaders,
  operation: string,
  timeoutMs = 15_000,
  fetcher: typeof fetch = fetch,
): Promise<T> {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), timeoutMs);

  try {
    let response: Response;
    try {
      response = await fetcher(url, {
        method: "POST",
        headers,
        body: JSON.stringify(payload),
        signal: controller.signal,
      });
    } catch (reason) {
      if (controller.signal.aborted) {
        throw new Error(`${operation} timed out after ${Math.ceil(timeoutMs / 1000)} seconds.`);
      }
      throw new Error(reason instanceof Error ? reason.message : `${operation} failed.`);
    }

    let body: string;
    try {
      body = await response.text();
    } catch {
      if (controller.signal.aborted) {
        throw new Error(`${operation} timed out after ${Math.ceil(timeoutMs / 1000)} seconds.`);
      }
      throw new Error(`${operation} returned an unreadable response.`);
    }

    let data: unknown;
    try {
      data = JSON.parse(body);
    } catch {
      throw new Error(`${operation} returned an invalid response.`);
    }

    if (!response.ok) {
      const detail = data && typeof data === "object" ? data as JsonError : {};
      throw new Error(
        detail.msg || detail.message || detail.error || `${operation} failed (HTTP ${response.status}).`,
      );
    }
    return data as T;
  } finally {
    clearTimeout(timeout);
  }
}
