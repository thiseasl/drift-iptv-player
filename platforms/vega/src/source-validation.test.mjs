import assert from "node:assert/strict";
import test from "node:test";
import { validateM3uSourceUrl, validateXtreamServerUrl } from "./source-validation.ts";

test("accepts HTTP and HTTPS M3U URLs, including provider query tokens", () => {
  assert.equal(validateM3uSourceUrl("https://provider.example/list.m3u?token=abc"), null);
  assert.equal(validateM3uSourceUrl("http://provider.example:8080/playlist"), null);
});

test("rejects malformed and credential-bearing M3U URLs", () => {
  for (const url of ["", "file:///playlist.m3u", "not-a-url", "https://user:pass@provider.example/list.m3u"]) {
    assert.notEqual(validateM3uSourceUrl(url), null, url);
  }
});

test("accepts a clean Xtream server base URL", () => {
  assert.equal(validateXtreamServerUrl("https://provider.example:8080"), null);
  assert.equal(validateXtreamServerUrl("http://provider.example:8080/player_api.php"), null);
});

test("rejects Xtream URLs with user-info, query strings or fragments", () => {
  for (const url of [
    "https://user:pass@provider.example",
    "https://provider.example?username=leak",
    "https://provider.example#fragment",
    "ftp://provider.example",
    "not-a-url",
  ]) {
    assert.notEqual(validateXtreamServerUrl(url), null, url);
  }
});
