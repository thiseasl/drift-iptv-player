import assert from "node:assert/strict";
import { createServer, type IncomingMessage, type ServerResponse } from "node:http";
import { createServer as createHttpsServer } from "node:https";
import { execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";
import { parseM3u } from "../m3u-parser.js";
import { buildXtreamAccountUrl, buildXtreamApiUrl } from "../xtream-urls.js";

const SAMPLE_M3U = [
  "#EXTM3U",
  '#EXTINF:-1 tvg-id="news.hd" group-title="News",News HD',
  "https://stream.example/live/news.m3u8",
  "#EXTINF:-1,Movie Night",
  "https://stream.example/movie/1.mp4",
].join("\n");

const SAMPLE_M3U8 = [
  "#EXTM3U",
  "#EXT-X-VERSION:3",
  '#EXTINF:-1 tvg-id="radio.1" group-title="Radio",Radio One',
  "https://stream.example/live/radio.aac",
].join("\n");

function listen(server: ReturnType<typeof createServer> | ReturnType<typeof createHttpsServer>): Promise<number> {
  return new Promise((resolve, reject) => {
    server.listen(0, "127.0.0.1", () => {
      const address = server.address();
      if (!address || typeof address === "string") {
        reject(new Error("Server did not bind a TCP port"));
        return;
      }
      resolve(address.port);
    });
    server.on("error", reject);
  });
}

function close(server: ReturnType<typeof createServer> | ReturnType<typeof createHttpsServer>): Promise<void> {
  return new Promise((resolve, reject) => {
    server.close((error) => (error ? reject(error) : resolve()));
  });
}

async function downloadText(url: string, tlsInsecure = false): Promise<{ status: number; body: string; redirected: boolean }> {
  const previous = process.env.NODE_TLS_REJECT_UNAUTHORIZED;
  if (tlsInsecure) process.env.NODE_TLS_REJECT_UNAUTHORIZED = "0";
  try {
    const response = await fetch(url, { redirect: "follow" });
    return { status: response.status, body: await response.text(), redirected: response.redirected };
  } finally {
    if (tlsInsecure) {
      if (previous === undefined) delete process.env.NODE_TLS_REJECT_UNAUTHORIZED;
      else process.env.NODE_TLS_REJECT_UNAUTHORIZED = previous;
    }
  }
}

function playlistHandler(request: IncomingMessage, response: ServerResponse): void {
  const url = new URL(request.url ?? "/", "http://127.0.0.1");
  if (url.pathname === "/redirect.m3u") {
    response.writeHead(302, { Location: "/list.m3u" });
    response.end();
    return;
  }
  if (url.pathname === "/list.m3u") {
    response.writeHead(200, { "Content-Type": "audio/x-mpegurl" });
    response.end(SAMPLE_M3U);
    return;
  }
  if (url.pathname === "/list.m3u8") {
    response.writeHead(200, { "Content-Type": "application/vnd.apple.mpegurl" });
    response.end(SAMPLE_M3U8);
    return;
  }
  if (url.pathname === "/empty.m3u") {
    response.writeHead(200, { "Content-Type": "audio/x-mpegurl" });
    response.end("");
    return;
  }
  if (url.pathname === "/malformed.m3u") {
    response.writeHead(200, { "Content-Type": "text/plain" });
    response.end("not a playlist\n<<<>>>");
    return;
  }
  if (url.pathname === "/player_api.php") {
    if (url.searchParams.get("username") !== "user" || url.searchParams.get("password") !== "pass") {
      response.writeHead(401, { "Content-Type": "application/json" });
      response.end(JSON.stringify({ user_info: { auth: 0 } }));
      return;
    }
    if (url.searchParams.get("action") === "get_live_streams") {
      response.writeHead(200, { "Content-Type": "application/json" });
      response.end(JSON.stringify([{ stream_id: 11, name: "News HD", category_id: "1" }]));
      return;
    }
    response.writeHead(200, { "Content-Type": "application/json" });
    response.end(JSON.stringify({ user_info: { auth: 1, status: "Active" } }));
    return;
  }
  if (url.pathname === "/xtream-redirect") {
    response.writeHead(302, { Location: `/player_api.php?username=user&password=pass` });
    response.end();
    return;
  }
  response.writeHead(404);
  response.end("missing");
}

test("HTTP and HTTPS M3U/M3U8 downloads parse live and movie rows", async () => {
  const httpServer = createServer(playlistHandler);
  const httpPort = await listen(httpServer);
  const certDir = mkdtempSync(join(tmpdir(), "drift-playlist-"));
  execFileSync("openssl", [
    "req", "-x509", "-newkey", "rsa:2048", "-nodes",
    "-keyout", join(certDir, "key.pem"),
    "-out", join(certDir, "cert.pem"),
    "-days", "1",
    "-subj", "/CN=127.0.0.1",
  ]);
  const httpsServer = createHttpsServer(
    { key: readFileSync(join(certDir, "key.pem")), cert: readFileSync(join(certDir, "cert.pem")) },
    playlistHandler,
  );
  const httpsPort = await listen(httpsServer);
  try {
    const httpM3u = await downloadText(`http://127.0.0.1:${httpPort}/list.m3u`);
    const httpsM3u8 = await downloadText(`https://127.0.0.1:${httpsPort}/list.m3u8`, true);
    assert.equal(httpM3u.status, 200);
    assert.equal(httpsM3u8.status, 200);
    assert.deepEqual(parseM3u(httpM3u.body).map((channel) => channel.name), ["News HD", "Movie Night"]);
    assert.equal(parseM3u(httpsM3u8.body)[0]?.name, "Radio One");
  } finally {
    await close(httpServer);
    await close(httpsServer);
  }
});

test("playlist redirects are followed for M3U and Xtream account URLs", async () => {
  const httpServer = createServer(playlistHandler);
  const port = await listen(httpServer);
  try {
    const redirected = await downloadText(`http://127.0.0.1:${port}/redirect.m3u`);
    assert.equal(redirected.status, 200);
    assert.equal(redirected.redirected, true);
    assert.equal(parseM3u(redirected.body).length, 2);

    const xtream = await downloadText(`http://127.0.0.1:${port}/xtream-redirect`);
    assert.equal(xtream.status, 200);
    assert.equal(JSON.parse(xtream.body).user_info.auth, 1);
  } finally {
    await close(httpServer);
  }
});

test("empty and malformed playlist responses yield no channels", async () => {
  const httpServer = createServer(playlistHandler);
  const port = await listen(httpServer);
  try {
    const empty = await downloadText(`http://127.0.0.1:${port}/empty.m3u`);
    const malformed = await downloadText(`http://127.0.0.1:${port}/malformed.m3u`);
    assert.equal(empty.body, "");
    assert.deepEqual(parseM3u(empty.body), []);
    assert.deepEqual(parseM3u(malformed.body), []);
  } finally {
    await close(httpServer);
  }
});

test("Xtream HTTP and HTTPS account URLs keep credentials in query parameters", async () => {
  const httpUrl = buildXtreamAccountUrl({ host: "http://provider.example:8080", username: "user", password: "pass" });
  const httpsUrl = buildXtreamApiUrl(
    { host: "https://provider.example", username: "user", password: "pass" },
    "get_live_streams",
  );
  assert.equal(httpUrl.protocol, "http:");
  assert.equal(httpsUrl.protocol, "https:");
  assert.equal(httpUrl.pathname, "/player_api.php");
  assert.equal(httpsUrl.searchParams.get("action"), "get_live_streams");

  const httpServer = createServer(playlistHandler);
  const port = await listen(httpServer);
  try {
    const live = await downloadText(`http://127.0.0.1:${port}/player_api.php?username=user&password=pass&action=get_live_streams`);
    const denied = await downloadText(`http://127.0.0.1:${port}/player_api.php?username=user&password=wrong`);
    assert.equal(JSON.parse(live.body)[0].name, "News HD");
    assert.equal(denied.status, 401);
  } finally {
    await close(httpServer);
  }
});
