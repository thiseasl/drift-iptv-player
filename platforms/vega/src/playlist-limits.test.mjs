import assert from "node:assert/strict";
import test from "node:test";
import { exceedsPlaylistByteLimit, utf8ByteLength } from "./playlist-limits.ts";

test("counts UTF-8 bytes for ASCII, accented, BMP and supplementary characters", () => {
  assert.equal(utf8ByteLength("DRIFT"), 5);
  assert.equal(utf8ByteLength("é"), 2);
  assert.equal(utf8ByteLength("€"), 3);
  assert.equal(utf8ByteLength("😀"), 4);
  assert.equal(utf8ByteLength("Aé€😀"), 10);
});

test("accepts a playlist exactly at the byte limit", () => {
  assert.equal(exceedsPlaylistByteLimit("12345", 5), false);
});

test("rejects a playlist above the byte limit using encoded byte size", () => {
  assert.equal(exceedsPlaylistByteLimit("ééé", 5), true);
  assert.equal(exceedsPlaylistByteLimit("😀😀", 7), true);
});
