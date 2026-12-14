import { cp, mkdir, rm } from "node:fs/promises";
import { resolve } from "node:path";

const platform = process.argv[2];
if (platform !== "tizen" && platform !== "webos") {
  throw new Error("Usage: node scripts/stage-platform.mjs <tizen|webos>");
}

const appRoot = process.cwd();
const repoRoot = resolve(appRoot, "../..");
const packageRoot = resolve(repoRoot, "platforms", platform, "package");
const manifestName = platform === "tizen" ? "config.xml" : "appinfo.json";
const manifestPath = resolve(repoRoot, "platforms", platform, manifestName);

await rm(packageRoot, { recursive: true, force: true });
await mkdir(packageRoot, { recursive: true });
await cp(resolve(appRoot, "dist"), packageRoot, { recursive: true });
await cp(manifestPath, resolve(packageRoot, manifestName));
process.stdout.write(`Staged ${platform} app files at ${packageRoot}\n`);
