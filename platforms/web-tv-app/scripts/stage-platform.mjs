import { cp, mkdir, rm } from "node:fs/promises";
import { resolve } from "node:path";
import { access, readFile } from "node:fs/promises";

const platform = process.argv[2];
const packagedPlatforms = new Set(["tizen", "webos"]);
const hostedTvPlatforms = new Set(["vidaa", "whale", "titan"]);
if (!packagedPlatforms.has(platform) && !hostedTvPlatforms.has(platform)) {
  throw new Error("Usage: node scripts/stage-platform.mjs <tizen|webos|vidaa|whale|titan>. DRIFT does not ship a desktop or phone browser player.");
}

const appRoot = process.cwd();
const repoRoot = resolve(appRoot, "../..");
const packageRoot = resolve(repoRoot, "platforms", platform, "package");

await rm(packageRoot, { recursive: true, force: true });
await mkdir(packageRoot, { recursive: true });
await cp(resolve(appRoot, "dist"), packageRoot, { recursive: true });

const manifestName = platform === "tizen"
  ? "config.xml"
  : platform === "webos"
    ? "appinfo.json"
    : "app.json";
const manifestPath = resolve(repoRoot, "platforms", platform, manifestName);
await cp(manifestPath, resolve(packageRoot, manifestName));

const indexPath = resolve(packageRoot, "index.html");
await access(indexPath);
const index = await readFile(indexPath, "utf8");
if (!index.includes("id=\"app\"") || !index.includes("<script")) {
  throw new Error(`Staged ${platform} package is missing the DRIFT application entry point.`);
}

process.stdout.write(`Staged ${platform} app files at ${packageRoot}\n`);
