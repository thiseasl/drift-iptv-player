/** Validate provider source addresses before any network request is made. */
const HTTP_URL = /^https?:\/\/([^/?#\s]+)(?:\/[^?#\s]*)?(?:\?[^#\s]*)?(?:#.*)?$/i;
const SERVER_URL = /^https?:\/\/([^/?#\s]+)(?:\/[^?#\s]*)?$/i;

function hasSafeAuthority(url: string, pattern: RegExp): boolean {
  const match = pattern.exec(url.trim());
  if (!match) return false;
  const authority = match[1];
  return Boolean(authority) && !authority.includes("@");
}

export function validateM3uSourceUrl(url: string): string | null {
  if (!hasSafeAuthority(url, HTTP_URL)) return "Enter a valid HTTP or HTTPS playlist URL without embedded credentials.";
  return null;
}

export function validateXtreamServerUrl(url: string): string | null {
  if (!hasSafeAuthority(url, SERVER_URL)) return "Enter an HTTP or HTTPS server URL without embedded credentials, query parameters or fragments.";
  return null;
}
