export const MAX_PLAYLIST_BYTES = 25 * 1024 * 1024;

/** Count UTF-8 bytes without relying on TextEncoder availability in the TV runtime. */
export function utf8ByteLength(value: string): number {
  let bytes = 0;
  for (let index = 0; index < value.length; index += 1) {
    const code = value.charCodeAt(index);
    if (code <= 0x7f) {
      bytes += 1;
    } else if (code <= 0x7ff) {
      bytes += 2;
    } else if (
      code >= 0xd800 &&
      code <= 0xdbff &&
      index + 1 < value.length &&
      value.charCodeAt(index + 1) >= 0xdc00 &&
      value.charCodeAt(index + 1) <= 0xdfff
    ) {
      bytes += 4;
      index += 1;
    } else {
      // Includes BMP characters and unpaired surrogates encoded as U+FFFD.
      bytes += 3;
    }
  }
  return bytes;
}

export function exceedsPlaylistByteLimit(value: string, limit = MAX_PLAYLIST_BYTES): boolean {
  return utf8ByteLength(value) > limit;
}
