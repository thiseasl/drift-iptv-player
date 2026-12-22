import test from "node:test";
import assert from "node:assert/strict";
import {
  getAdaptiveStreamType,
  resolveAdaptiveStreamType,
  sniffAdaptiveManifest,
} from "./adaptive-playback.ts";

test("recognizes HLS manifests with query strings and fragments", () => {
  assert.equal(getAdaptiveStreamType("https://cdn.example/live/index.m3u8?token=abc"), "HLS");
  assert.equal(getAdaptiveStreamType("https://cdn.example/live/index.M3U8#live"), "HLS");
});

test("recognizes DASH manifests with query strings", () => {
  assert.equal(getAdaptiveStreamType("https://cdn.example/movie/manifest.mpd?auth=abc"), "DASH");
});

test("recognizes extensionless HLS and DASH URLs from path or query hints", () => {
  assert.equal(getAdaptiveStreamType("https://cdn.example/live/channel/123?output=m3u8"), "HLS");
  assert.equal(getAdaptiveStreamType("https://cdn.example/hls/channel/123"), "HLS");
  assert.equal(getAdaptiveStreamType("https://cdn.example/dash/movie/9?token=abc"), "DASH");
  assert.equal(getAdaptiveStreamType("https://cdn.example/movie/9?format=mpd"), "DASH");
});

test("leaves progressive URLs in URL mode", () => {
  assert.equal(getAdaptiveStreamType("https://cdn.example/movie.mp4"), null);
  assert.equal(getAdaptiveStreamType("https://cdn.example/live/channel/123"), null);
});

test("sniffs HLS and DASH manifests from response bodies", () => {
  assert.equal(sniffAdaptiveManifest("#EXTM3U\n#EXT-X-VERSION:3"), "HLS");
  assert.equal(sniffAdaptiveManifest("<?xml version=\"1.0\"?><MPD xmlns=\"urn:mpeg:dash:schema:mpd:2011\">"), "DASH");
  assert.equal(sniffAdaptiveManifest("not a manifest", "video/mp4"), null);
});

test("resolves extensionless adaptive streams by sniffing the first bytes", async () => {
  const fetchImpl = async () =>
    new Response("#EXTM3U\n#EXTINF:4,\nsegment.ts", {
      headers: { "content-type": "application/vnd.apple.mpegurl" },
    });
  assert.equal(await resolveAdaptiveStreamType("https://cdn.example/live/channel/123", fetchImpl), "HLS");
});
