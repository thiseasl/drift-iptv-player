import assert from "node:assert/strict";
import test from "node:test";
import { CategoryFilter, prefixCode } from "../category-filter.js";
import { parseM3u, stableJavaHashHex } from "../m3u-parser.js";
import { buildXtreamAccountUrl, buildXtreamApiUrl, buildXtreamStreamUrl } from "../xtream-urls.js";
import { parseXtreamSeriesEpisodes } from "../xtream-series.js";
import { parseXtreamVodInfo } from "../xtream-vod-info.js";
import { normalizeTrailerUrl } from "../trailer-url.js";
import { parseXmltvNowNext, parseXmltvSchedule, parseXmltvTimestamp } from "../xmltv.js";
import { parseXtreamAccountStatus, xtreamAccountError } from "../xtream-account.js";
import {
  canRetryPlayback,
  classifyPlaybackError,
  playbackRetryDelayMs,
  shouldRetryPlayback,
} from "../playback-retry.js";
import { filterAdultContent, isAdultContent } from "../content-policy.js";
import { buildProfileLibraryKey } from "../profile-library.js";
import {
  MAX_PROFILES,
  createProfileId,
  migrateLegacyProfiles,
  parseProfileList,
  validatedProfileName,
} from "../profiles.js";
import {
  MAX_SAVED_SOURCES,
  parseSavedSources,
  upsertSavedSource,
} from "../saved-sources.js";
import { parseSourceBackup, serializeSourceBackup } from "../source-backup.js";
import { normalizeUiLanguage, uiText } from "../ui-language.js";
import {
  createParentalPinRecord,
  isValidParentalPin,
  parseParentalPinRecord,
  verifyParentalPin,
} from "../parental-pin.js";
import { DriftLicensingClient } from "../licensing.js";

test("M3U parser handles quoted commas, metadata and EXTGRP fallback", () => {
  const channels = parseM3u([
    "#EXTM3U",
    '#EXTINF:-1 tvg-id="news.nl" tvg-logo="https://cdn/logo.png" group-title="News, Sports",Channel One',
    "https://provider/live/user/pass/1.ts",
    "#EXTINF:-1,Channel Two",
    "#EXTGRP:Kids",
    "https://provider/live/user/pass/2.ts",
  ].join("\n"));

  assert.equal(channels.length, 2);
  assert.equal(channels[0]?.name, "Channel One");
  assert.equal(channels[0]?.groupTitle, "News, Sports");
  assert.equal(channels[0]?.epgChannelId, "news.nl");
  assert.equal(channels[1]?.groupTitle, "Kids");
});

test("M3U parser preserves duplicate tvg IDs and content classification", () => {
  const channels = parseM3u([
    '#EXTINF:-1 tvg-id="same",Live',
    "https://provider/live/u/p/1.ts",
    '#EXTINF:-1 tvg-id="same",Movie',
    "https://provider/movie/u/p/2.mp4",
  ].join("\n"));

  assert.deepEqual(channels.map((channel) => channel.id), ["same", "same#2"]);
  assert.deepEqual(channels.map((channel) => channel.type), ["TV", "MOVIE"]);
});

test("M3U content classification only matches movie path segments", () => {
  const channels = parseM3u([
    "#EXTINF:-1,Uppercase movie path",
    "https://provider.example/MOVIE/user/pass/1.mp4",
    "#EXTINF:-1,Movie in query only",
    "https://provider.example/live/user/pass/2.ts?category=movie",
    "#EXTINF:-1,Movie in hostname only",
    "https://movie-provider.example/live/user/pass/3.ts",
    "#EXTINF:-1,Series path",
    "https://provider.example/SERIES/user/pass/4.mkv",
    "#EXTINF:-1,Series in query only",
    "https://provider.example/live/user/pass/5.ts?category=series",
  ].join("\n"));

  assert.deepEqual(channels.map((channel) => channel.type), ["MOVIE", "TV", "TV", "SERIES", "TV"]);
});

test("M3U parser skips orphan rows and creates stable fallback IDs", () => {
  const playlist = [
    "https://provider/live/u/p/orphan.ts",
    "#EXTINF:-1,Fallback",
    "https://provider/live/u/p/123.ts",
  ].join("\n");
  const first = parseM3u(playlist);
  const second = parseM3u(playlist);

  assert.equal(first.length, 1);
  assert.equal(first[0]?.id, second[0]?.id);
  assert.equal(first[0]?.id, `fallback#${stableJavaHashHex("https://provider/live/u/p/123.ts")}`);
});

test("Java-compatible hash uses unsigned hexadecimal output", () => {
  assert.equal(stableJavaHashHex("polygenelubricants"), "80000000");
});

test("category prefix parsing matches supported provider styles", () => {
  assert.equal(prefixCode("┃NL┃ NEDERLAND HD"), "NL");
  assert.equal(prefixCode("| UK | SPORTS"), "UK");
  assert.equal(prefixCode("[EN] Comedy"), "EN");
  assert.equal(prefixCode("NL: Kids"), "NL");
  assert.equal(prefixCode("│USA│ Movies"), "USA");
});

test("category filter is case-insensitive and empty configuration accepts all", () => {
  const filter = CategoryFilter.parse("nl, uk");

  assert.equal(filter.accepts("┃NL┃ NEDERLAND HD"), true);
  assert.equal(filter.accepts("|UK| SKY"), true);
  assert.equal(filter.accepts("┃DE┃ SPORT"), false);
  assert.equal(filter.accepts(null), false);

  const empty = CategoryFilter.parse("  ");
  assert.equal(empty.isEnabled, false);
  assert.equal(empty.accepts(null), true);
});

test("Xtream API URL encodes credentials and query parameters", () => {
  const url = buildXtreamApiUrl(
    { host: "https://provider.example:8443/base", username: "user name", password: "p&ss" },
    "get_live_streams",
  );

  assert.equal(url.pathname, "/base/player_api.php");
  assert.equal(url.searchParams.get("username"), "user name");
  assert.equal(url.searchParams.get("password"), "p&ss");
  assert.equal(url.searchParams.get("action"), "get_live_streams");
});

test("Xtream stream URL encodes each path segment", () => {
  const url = buildXtreamStreamUrl(
    { host: "https://provider.example/base/", username: "user/name", password: "p@ss", },
    "live",
    "file name.ts",
  );

  assert.equal(url, "https://provider.example/base/live/user%2Fname/p%40ss/file%20name.ts");
});

test("Xtream URL builders reject invalid and non-HTTP server URLs", () => {
  assert.throws(
    () => buildXtreamStreamUrl({ host: "not a URL", username: "u", password: "p" }, "live", "1.ts"),
    /Invalid Xtream server URL/,
  );
  assert.throws(
    () => buildXtreamApiUrl({ host: "ftp://provider.example", username: "u", password: "p" }, "get_live_streams"),
    /HTTP or HTTPS/,
  );
});


test("Xtream series episodes normalise season-keyed provider responses", () => {
  const episodes = parseXtreamSeriesEpisodes({
    episodes: {
      "2": [
        { id: 22, title: "Second season finale", episode_num: 2, container_extension: "mkv" },
        { id: 21, title: "Second season opener", episode_num: 1 },
      ],
      "1": [
        { id: 11, title: "Pilot", episode_num: 1, container_extension: "mp4" },
      ],
    },
  });

  assert.deepEqual(episodes.map((episode) => [episode.id, episode.season, episode.episodeNumber]), [
    ["11", "1", "1"],
    ["21", "2", "1"],
    ["22", "2", "2"],
  ]);
  assert.equal(episodes[1]?.containerExtension, "mp4");
  assert.equal(episodes[2]?.containerExtension, "mkv");
});

test("Xtream series episode normalizer supports flat arrays and ignores malformed rows", () => {
  const episodes = parseXtreamSeriesEpisodes({
    episodes: [
      { episode_id: "7", name: "Flat episode", season: 3, episode_num: 4 },
      { title: "Missing ID" },
      null,
    ],
  });

  assert.equal(episodes.length, 1);
  assert.deepEqual(episodes[0], {
    id: "7",
    title: "Flat episode",
    season: "3",
    episodeNumber: "4",
    containerExtension: "mp4",
  });
});

test("Xtream series episode normalizer safely handles empty and invalid payloads", () => {
  assert.deepEqual(parseXtreamSeriesEpisodes({ episodes: {} }), []);
  assert.deepEqual(parseXtreamSeriesEpisodes({ episodes: [] }), []);
  assert.deepEqual(parseXtreamSeriesEpisodes({ episodes: null }), []);
  assert.deepEqual(parseXtreamSeriesEpisodes(null), []);
});

test("Trailer URLs accept http(s) and YouTube ids, and reject placeholders", () => {
  assert.equal(normalizeTrailerUrl("dQw4w9wgGcQ"), "https://www.youtube.com/watch?v=dQw4w9wgGcQ");
  assert.equal(normalizeTrailerUrl("https://cdn.example/trailer.mp4"), "https://cdn.example/trailer.mp4");
  assert.equal(normalizeTrailerUrl("n/a"), null);
  assert.equal(normalizeTrailerUrl("javascript:alert(1)"), null);
  assert.equal(normalizeTrailerUrl(""), null);
});

test("Xtream VOD info reads plot, rating and a real trailer URL", () => {
  const info = parseXtreamVodInfo({
    info: {
      plot: "A quiet harbour town.",
      genre: "Drama",
      duration: "01:42:00",
      rating: "7.4",
      youtube_trailer: "dQw4w9wgGcQ",
      movie_image: "https://cdn.example/poster.jpg",
    },
  });
  assert.equal(info.plot, "A quiet harbour town.");
  assert.equal(info.genre, "Drama");
  assert.equal(info.duration, "01:42:00");
  assert.equal(info.rating, "7.4");
  assert.equal(info.trailerUrl, "https://www.youtube.com/watch?v=dQw4w9wgGcQ");
  assert.equal(info.coverUrl, "https://cdn.example/poster.jpg");
  assert.equal(parseXtreamVodInfo({ info: { trailer: "none" } }).trailerUrl, null);
});
test("M3U parser handles CRLF, blank lines, malformed entries and duplicate fallback IDs", () => {
  const content = [
    "#EXTM3U",
    "",
    "https://provider.example/live/u/p/orphan.ts",
    "#EXTINF:-1,First channel",
    "https://provider.example/live/u/p/1.ts",
    "#EXTINF:-1,First channel",
    "https://provider.example/live/u/p/1.ts",
    "#EXTINF:-1 tvg-id=\"\" group-title=\"  \",   ",
    "https://provider.example/live/u/p/2.ts",
  ].join("\r\n");
  const channels = parseM3u(content);
  assert.equal(channels.length, 3);
  assert.equal(channels[0]?.name, "First channel");
  assert.equal(channels[1]?.id, `${channels[0]?.id}#2`);
  assert.equal(channels[2]?.name, "Kanaal 2");
  assert.equal(channels[2]?.groupTitle, null);
});

test("Xtream API URL keeps a base path and safely encodes optional parameters", () => {
  const url = buildXtreamApiUrl(
    { host: "https://provider.example:8443/portal/", username: "u&ser", password: "p?ss" },
    "get_vod_streams",
    { category_id: "10/20", include_adult: "0" },
  );
  assert.equal(url.pathname, "/portal/player_api.php");
  assert.equal(url.searchParams.get("username"), "u&ser");
  assert.equal(url.searchParams.get("password"), "p?ss");
  assert.equal(url.searchParams.get("category_id"), "10/20");
  assert.equal(url.searchParams.get("include_adult"), "0");
});

test("Xtream URL builders reject credentials embedded in the host URL", () => {
  assert.throws(
    () => buildXtreamApiUrl({ host: "https://user:pass@provider.example", username: "u", password: "p" }, "get_live_streams"),
    /Invalid Xtream server URL/,
  );
  assert.throws(
    () => buildXtreamStreamUrl({ host: "https://provider.example/path?token=x", username: "u", password: "p" }, "live", "1.ts"),
    /Invalid Xtream server URL/,
  );
});

 
test("Xtream URL builders reject empty or whitespace-only usernames", () => {
  for (const username of ["", "   ", "\t"]) {
    assert.throws(
      () => buildXtreamApiUrl({ host: "https://provider.example", username, password: "p" }, "get_live_streams"),
      /username must not be empty/,
    );
    assert.throws(
      () => buildXtreamStreamUrl({ host: "https://provider.example", username, password: "p" }, "live", "1.ts"),
      /username must not be empty/,
    );
  }
});

test("XMLTV timestamp parser applies positive and negative timezone offsets", () => {
  assert.equal(parseXmltvTimestamp("20261217220000 +0200"), Date.UTC(2026, 11, 17, 20, 0, 0));
  assert.equal(parseXmltvTimestamp("20261217190000 -0500"), Date.UTC(2026, 11, 18, 0, 0, 0));
  assert.equal(parseXmltvTimestamp("202612172000"), Date.UTC(2026, 11, 17, 20, 0, 0));
  assert.equal(parseXmltvTimestamp("not-a-date"), null);
});

test("XMLTV parser returns Now and Next per channel and decodes programme titles", () => {
  const xml = [
    '<tv>',
    '<programme start="20261217200000 +0000" stop="20261217210000 +0000" channel="news">',
    '<title lang="en">News &amp; Weather</title></programme>',
    '<programme start="20261217210000 +0000" stop="20261217220000 +0000" channel="news">',
    '<title><![CDATA[Evening <Report>]]></title></programme>',
    '<programme start="20261217230000 +0000" stop="20261218000000 +0000" channel="sports">',
    '<title>Late Match</title></programme>',
    '</tv>',
  ].join("");
  const guide = parseXmltvNowNext(xml, Date.UTC(2026, 11, 17, 20, 30, 0));

  assert.equal(guide.get("news")?.now?.title, "News & Weather");
  assert.equal(guide.get("news")?.next?.title, "Evening <Report>");
  assert.equal(parseXmltvSchedule([
    '<programme start="20261217200000 +0000" stop="20261217210000 +0000" channel="news">',
    "<title>News</title><desc>Headlines &amp; weather</desc></programme>",
  ].join(""), 10).get("news")?.[0]?.description, "Headlines & weather");
  assert.equal(guide.get("sports")?.now, null);
  assert.equal(guide.get("sports")?.next?.title, "Late Match");
});

test("XMLTV parser skips malformed, empty and non-positive programme ranges", () => {
  const xml = [
    '<programme start="invalid" stop="20261217210000 +0000" channel="bad"><title>Bad time</title></programme>',
    '<programme start="20261217210000 +0000" stop="20261217200000 +0000" channel="bad"><title>Reverse range</title></programme>',
    '<programme start="20261217200000 +0000" stop="20261217210000 +0000" channel="missing-title"></programme>',
  ].join("");
  assert.equal(parseXmltvNowNext(xml, Date.UTC(2026, 11, 17, 20, 30)).size, 0);
});

test("M3U parser prevents collisions between duplicate-ID suffixes and explicit provider IDs", () => {
  const channels = parseM3u([
    '#EXTINF:-1 tvg-id="news",First news',
    "https://provider.example/live/u/p/1.ts",
    '#EXTINF:-1 tvg-id="news",Second news',
    "https://provider.example/live/u/p/2.ts",
    '#EXTINF:-1 tvg-id="news#2",Explicit suffixed ID',
    "https://provider.example/live/u/p/3.ts",
    '#EXTINF:-1 tvg-id="news",Third news',
    "https://provider.example/live/u/p/4.ts",
  ].join("\n"));

  assert.deepEqual(channels.map((channel) => channel.id), [
    "news",
    "news#2",
    "news#2#2",
    "news#3",
  ]);
  assert.equal(new Set(channels.map((channel) => channel.id)).size, channels.length);
});

test("Playback retry policy retries transient failures only", () => {
  assert.equal(shouldRetryPlayback(new Error("Network request failed")), true);
  assert.equal(shouldRetryPlayback(new Error("Request timed out")), true);
  assert.equal(shouldRetryPlayback(new Error("Failed to fetch")), true);
  assert.equal(shouldRetryPlayback("The stream timed out"), true);
  assert.equal(shouldRetryPlayback({ status: 429 }), true);
  assert.equal(shouldRetryPlayback({ status: 404 }), false);
  assert.equal(shouldRetryPlayback("Unsupported codec"), false);
  assert.equal(classifyPlaybackError(new Error("unsupported codec")), "unsupported");
});

test("Playback retry policy uses bounded exponential backoff", () => {
  assert.equal(playbackRetryDelayMs(1), 1000);
  assert.equal(playbackRetryDelayMs(2), 2000);
  assert.equal(playbackRetryDelayMs(3), 4000);
  assert.equal(playbackRetryDelayMs(100), 8000);
  assert.equal(playbackRetryDelayMs(0), 0);
});

test("Playback retry policy stops after the attempt budget", () => {
  assert.equal(canRetryPlayback(0), true);
  assert.equal(canRetryPlayback(2), true);
  assert.equal(canRetryPlayback(3), false);
  assert.equal(canRetryPlayback(-1), false);
  assert.equal(canRetryPlayback(1.5), false);
});

test("adult content policy matches title and category labels case-insensitively", () => {
  assert.equal(isAdultContent("Adult Premium", "Entertainment"), true);
  assert.equal(isAdultContent("Late Night", "XXX"), true);
  assert.equal(isAdultContent("Erotic Collection", "Movies"), true);
  assert.equal(isAdultContent("Family Movie", "Drama"), false);
  assert.equal(isAdultContent(null, null), false);
});

test("adult content filtering hides provider-labelled adult entries only in kids mode", () => {
  const entries = [
    { title: "News", category: "World" },
    { title: "Late Night", category: "18+ Movies" },
  ];
  assert.deepEqual(filterAdultContent(entries, false, (entry) => entry.title, (entry) => entry.category), entries);
  assert.deepEqual(
    filterAdultContent(entries, true, (entry) => entry.title, (entry) => entry.category),
    [entries[0]],
  );
});

test("profile library keys isolate collection state by source and profile", () => {
  const mainKey = buildProfileLibraryKey("favourites", "source-1", "default");
  assert.notEqual(mainKey, buildProfileLibraryKey("favourites", "source-1", "kids"));
  assert.notEqual(mainKey, buildProfileLibraryKey("recent", "source-1", "default"));
  assert.notEqual(mainKey, buildProfileLibraryKey("favourites", "source-2", "default"));
  assert.throws(() => buildProfileLibraryKey("progress", "", "kids"), /source scope/);
  assert.throws(() => buildProfileLibraryKey("favourites", "source-1", "bad id"), /profile ID/);
});

test("named TV profiles are bounded and migrate the legacy Kids Mode profile", () => {
  assert.equal(validatedProfileName("  Family  "), "Family");
  assert.equal(validatedProfileName(""), null);
  assert.equal(validatedProfileName("x".repeat(25)), null);
  const parsed = parseProfileList(JSON.stringify([
    { id: "default", name: "Default", kids: false },
    { id: "family", name: "Family", kids: false },
  ]));
  assert.equal(parsed.length, 2);
  const migrated = migrateLegacyProfiles("kids", parsed);
  assert.equal(migrated.some((profile) => profile.id === "kids" && profile.kids), true);
  assert.equal(parseProfileList("not-json")[0]?.id, "default");
  const generated = createProfileId();
  assert.match(generated, /^p[0-9a-f]{16}$/);
  assert.equal(MAX_PROFILES, 8);
});

test("saved sources keep non-secret metadata and stay bounded", () => {
  const parsed = parseSavedSources(JSON.stringify([
    { id: "one", name: "Home", type: "m3u", playlistUrl: "https://provider.example/a.m3u" },
    { id: "two", name: "Xtream", type: "xtream", host: "https://provider.example", username: "user", accountKey: "acct-1" },
    { id: "bad", name: "Broken", type: "xtream", host: "https://provider.example" },
  ]));
  assert.equal(parsed.length, 2);
  assert.equal(parsed[1]?.accountKey, "acct-1");
  assert.equal(parseSavedSources(JSON.stringify([
    { id: "secret", name: "Xtream", type: "xtream", host: "https://provider.example", username: "user", accountKey: "bad/key", password: "nope" },
  ]))[0]?.accountKey, undefined);
  const updated = upsertSavedSource(parsed, {
    id: "three",
    name: "Backup",
    type: "m3u",
    playlistUrl: "https://provider.example/b.m3u",
  });
  assert.equal(updated[0]?.id, "three");
  assert.equal(MAX_SAVED_SOURCES, 8);
  assert.equal(parseSavedSources("not-json").length, 0);
});

test("parental PIN hashing accepts only matching 6-12 digit PINs", async () => {
  assert.equal(isValidParentalPin("12345"), false);
  assert.equal(isValidParentalPin("123456"), true);
  const record = await createParentalPinRecord(
    "246810",
    async (value) => `hash:${value}`,
    () => "salt",
  );
  assert.equal(record.hash, "hash:salt:246810");
  assert.equal(await verifyParentalPin("246810", record, async (value) => `hash:${value}`), true);
  assert.equal(await verifyParentalPin("246811", record, async (value) => `hash:${value}`), false);
  assert.equal(parseParentalPinRecord(JSON.stringify(record))?.hash, record.hash);
  assert.equal(parseParentalPinRecord("not-json"), null);
  const portable = await createParentalPinRecord("135790");
  assert.equal(await verifyParentalPin("135790", portable), true);
  assert.equal(await verifyParentalPin("135791", portable), false);
});


test("licensing refresh failure keeps the existing anonymous identity", async () => {
  const storage = new Map<string, string>([
    ["drift.auth.session.v1", JSON.stringify({
      access_token: "old-access",
      refresh_token: "keep-me",
      expires_at: 1,
    })],
  ]);
  const originalFetch = globalThis.fetch;
  globalThis.fetch = (async () => new Response(JSON.stringify({ msg: "refresh failed" }), { status: 401 })) as typeof fetch;
  try {
    const client = new DriftLicensingClient({
      supabaseUrl: "https://example.supabase.co",
      anonKey: "anon",
      platform: "tizen",
    }, {
      getItem: (key) => storage.get(key) ?? null,
      setItem: (key, value) => { storage.set(key, value); },
    });
    await assert.rejects(() => client.initialize(), /refresh failed|could not be created|session/i);
    assert.equal(JSON.parse(storage.get("drift.auth.session.v1") ?? "{}").refresh_token, "keep-me");
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test("XMLTV parser enforces a programme-count limit and accepts the exact boundary", () => {
  const xml = [
    '<programme start="20261217200000 +0000" stop="20261217210000 +0000" channel="news"><title>One</title></programme>',
    '<programme start="20261217210000 +0000" stop="20261217220000 +0000" channel="news"><title>Two</title></programme>',
  ].join("");
  assert.equal(parseXmltvNowNext(xml, Date.UTC(2026, 11, 17, 20, 30), 2).get("news")?.next?.title, "Two");
  assert.throws(() => parseXmltvNowNext(xml, Date.UTC(2026, 11, 17, 20, 30), 1), /maximum of 1 programmes/);
  assert.throws(() => parseXmltvNowNext(xml, Date.now(), 0), /positive safe integer/);
});

test("source backup exports non-secret playlist locations and rejects passwords", () => {
  const raw = serializeSourceBackup([
    { id: "1", name: "Home", type: "m3u", playlistUrl: "https://provider.example/list.m3u", xmltvUrl: "https://provider.example/guide.xml" },
    { id: "2", name: "Xtream", type: "xtream", host: "https://provider.example:8080", username: "viewer", xmltvUrl: undefined, accountKey: "secret-locator" },
  ]);
  assert.equal(raw.includes("password"), false);
  assert.equal(raw.includes("secret-locator"), false);
  const parsed = parseSourceBackup(raw);
  assert.equal(parsed.length, 2);
  assert.equal(parsed[0]?.playlistUrl, "https://provider.example/list.m3u");
  assert.equal(parsed[1]?.username, "viewer");
  assert.deepEqual(parseSourceBackup("{\"format\":\"other\",\"version\":1,\"sources\":[]}"), []);
});

test("UI language packs fall back to English and interpolate counts", () => {
  assert.equal(normalizeUiLanguage("el-GR"), "el");
  assert.equal(normalizeUiLanguage("zz"), "en");
  assert.equal(uiText("es", "help"), "Ayuda");
  assert.equal(uiText("fr", "help"), "Aide");
  assert.equal(uiText("de", "help"), "Hilfe");
  assert.equal(uiText("es", "noPlaylistChannels"), "No se encontraron canales en esta lista.");
  assert.equal(uiText("fr", "noPlaylistChannels"), "Aucune chaîne n’a été trouvée dans cette liste.");
  assert.match(uiText("en", "importSucceeded", { count: 2 }), /2 sources/);
  assert.equal(uiText("el", "connecting"), "Σύνδεση…");
  assert.equal(uiText("de", "installedAppOnlyTv"), "DRIFT ist nur als installierte TV- oder Geräte-App verfügbar.");
  assert.equal(uiText("el", "webosPlaybackFailed"), "Ο αναπαραγωγέας της τηλεόρασης LG δεν μπόρεσε να αναπαραγάγει αυτή τη ροή.");
  assert.equal(uiText("fr", "playlistFallback"), "Liste");
});

test("M3U parser returns no channels for empty or malformed bodies", () => {
  assert.deepEqual(parseM3u(""), []);
  assert.deepEqual(parseM3u("not a playlist"), []);
  assert.deepEqual(parseM3u("#EXTM3U\n#EXTINF:-1,Broken\n"), []);
});

test("Xtream URL builders accept HTTP and HTTPS provider hosts", () => {
  const http = buildXtreamAccountUrl({ host: "http://provider.example:8080", username: "user", password: "pass" });
  const https = buildXtreamAccountUrl({ host: "https://provider.example", username: "user", password: "pass" });
  assert.equal(http.protocol, "http:");
  assert.equal(https.protocol, "https:");
  assert.equal(http.pathname, "/player_api.php");
});

test("Xtream account parser rejects unauthenticated and expired providers", () => {
  assert.equal(xtreamAccountError(parseXtreamAccountStatus({ user_info: { auth: 0 } })), "The Xtream username or password was rejected.");
  const expired = parseXtreamAccountStatus({ user_info: { auth: "1", status: "Expired", exp_date: "1" } }, 2_000);
  assert.equal(expired.expired, true);
  assert.match(xtreamAccountError(expired) ?? "", /expired/);
  const active = parseXtreamAccountStatus({ user_info: { auth: "1", status: "Active", exp_date: "4102444800" } }, Date.UTC(2026, 0, 1));
  assert.equal(xtreamAccountError(active), null);
});
