import { uiText } from "@drift/web-tv-core";

/** Validate provider source addresses before any network request is made. */
const HTTP_URL = /^https?:\/\/([^/?#\s]+)(?:\/[^?#\s]*)?(?:\?[^#\s]*)?(?:#.*)?$/i;
const SERVER_URL = /^https?:\/\/([^/?#\s]+)(?:\/[^?#\s]*)?$/i;

function hasSafeAuthority(url: string, pattern: RegExp): boolean {
  const match = pattern.exec(url.trim());
  if (!match) return false;
  const authority = match[1];
  return Boolean(authority) && !authority.includes("@");
}

export function validateM3uSourceUrl(url: string, language = "en"): string | null {
  if (!hasSafeAuthority(url, HTTP_URL)) return uiText(language, "invalidM3uUrl");
  return null;
}

export function validateXtreamServerUrl(url: string, language = "en"): string | null {
  if (!hasSafeAuthority(url, SERVER_URL)) return uiText(language, "invalidXtreamUrl");
  return null;
}
