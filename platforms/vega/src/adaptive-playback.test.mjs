import test from "node:test";
import assert from "node:assert/strict";
import { getAdaptiveStreamType } from "./adaptive-playback.ts";

test("recognizes HLS manifests with query strings and fragments", () => {
  assert.equal(getAdaptiveStreamType("https://cdn.example/live/index.m3u8?token=abc"), "HLS");
  assert.equal(getAdaptiveStreamType("https://cdn.example/live/index.M3U8#live"), "HLS");
});

test("recognizes DASH manifests with query strings", () => {
  assert.equal(getAdaptiveStreamType("https://cdn.example/movie/manifest.mpd?auth=abc"), "DASH");
});

test("leaves progressive and extensionless URLs in URL mode", () => {
  assert.equal(getAdaptiveStreamType("https://cdn.example/movie.mp4"), null);
  assert.equal(getAdaptiveStreamType("https://cdn.example/live/channel/123"), null);
});
