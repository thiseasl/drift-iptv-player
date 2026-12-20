import type { XtreamCredentials, XtreamStreamKind } from "./types.js";

function validateCredentials(credentials: XtreamCredentials): void {
  if (!credentials.username.trim()) {
    throw new TypeError("Xtream username must not be empty");
  }
}

function parsedBaseUrl(host: string): URL {
  let base: URL;
  try {
    base = new URL(host.endsWith("/") ? host : `${host}/`);
  } catch {
    throw new TypeError("Invalid Xtream server URL");
  }

  if (base.protocol !== "http:" && base.protocol !== "https:") {
    throw new TypeError("Xtream server URL must use HTTP or HTTPS");
  }
  if (!base.hostname || base.username || base.password || base.search || base.hash) {
    throw new TypeError("Invalid Xtream server URL");
  }
  return base;
}

export function buildXtreamAccountUrl(credentials: XtreamCredentials): URL {
  validateCredentials(credentials);
  const base = parsedBaseUrl(credentials.host);
  const endpoint = new URL("player_api.php", base);
  endpoint.searchParams.set("username", credentials.username);
  endpoint.searchParams.set("password", credentials.password);
  return endpoint;
}

export function buildXtreamApiUrl(
  credentials: XtreamCredentials,
  action: string,
  extra: Readonly<Record<string, string>> = {},
): URL {
  validateCredentials(credentials);
  const base = parsedBaseUrl(credentials.host);
  const endpoint = new URL("player_api.php", base);
  endpoint.searchParams.set("username", credentials.username);
  endpoint.searchParams.set("password", credentials.password);
  endpoint.searchParams.set("action", action);
  for (const [key, value] of Object.entries(extra)) endpoint.searchParams.set(key, value);
  return endpoint;
}

export function buildXtreamStreamUrl(
  credentials: XtreamCredentials,
  kind: XtreamStreamKind,
  file: string,
): string {
  validateCredentials(credentials);
  const base = parsedBaseUrl(credentials.host);
  const prefix = base.toString().replace(/\/+$/, "");
  const segments = [kind, credentials.username, credentials.password, file]
    .map((segment) => encodeURIComponent(segment));
  return `${prefix}/${segments.join("/")}`;
}
