/**
 * Format a cryptographically random 128-bit UUIDv4 installation identifier.
 * The caller supplies the platform CSPRNG; this module never falls back to Math.random.
 */
export function createInstallationId(randomBytes: (length: number) => Uint8Array): string {
  const bytes = randomBytes(16);
  if (bytes.length !== 16) {
    throw new Error("The secure random source must return exactly 16 random bytes.");
  }
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  const hex = Array.from(bytes, (value) => value.toString(16).padStart(2, "0")).join("");
  return [hex.slice(0, 8), hex.slice(8, 12), hex.slice(12, 16), hex.slice(16, 20), hex.slice(20)].join("-");
}
