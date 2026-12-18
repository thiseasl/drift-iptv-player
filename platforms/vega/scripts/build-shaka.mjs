import { createHash } from "node:crypto";
import { execFileSync } from "node:child_process";
import { copyFile, cp, mkdir, mkdtemp, readFile, readdir, rm, writeFile } from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const VERSION = "4.16.13";
const ARCHIVE_SHA256 = "1c06ca1c8502680f2e41609f7feb7483b5a16a78ec670e71a17eb3813e17d120";
const ARCHIVE_URL = "https://amzndevresources.com/vega/media-player/shaka-rel-v4.16.13-r1.2-devices_scope.tar.gz";
const scriptDirectory = path.dirname(fileURLToPath(import.meta.url));
const appRoot = path.resolve(scriptDirectory, "..");
const sourceRoot = path.join(appRoot, "src");
const shakaRoot = path.join(sourceRoot, "shakaplayer");
const markerPath = path.join(shakaRoot, ".build-version");
const expectedMarker = `${VERSION}\n${ARCHIVE_SHA256}\n`;
const compiledBundle = path.join(shakaRoot, "dist", "shaka-player.compiled.debug.js");

try {
  const marker = await readFile(markerPath, "utf8");
  await readFile(compiledBundle);
  if (marker === expectedMarker) {
    console.log(`Amazon Vega Shaka Player ${VERSION} is already prepared.`);
    process.exit(0);
  }
} catch {
  // A clean checkout or incomplete generated output needs a fresh build.
}

const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), "drift-vega-shaka-"));
try {
  const archivePath = process.env.DRIFT_SHAKA_ARCHIVE
    ? path.resolve(process.env.DRIFT_SHAKA_ARCHIVE)
    : path.join(temporaryDirectory, "shaka-rel.tar.gz");

  if (!process.env.DRIFT_SHAKA_ARCHIVE) {
    console.log("Downloading the official Amazon Vega Shaka source package...");
    const response = await fetch(ARCHIVE_URL, { signal: AbortSignal.timeout(60_000) });
    if (!response.ok) {
      throw new Error(`Amazon Shaka download failed (HTTP ${response.status}).`);
    }
    const bytes = Buffer.from(await response.arrayBuffer());
    if (bytes.length > 20 * 1024 * 1024) {
      throw new Error("The Amazon Shaka archive exceeded the 20 MB safety limit.");
    }
    await writeFile(archivePath, bytes);
  }

  const archiveBytes = await readFile(archivePath);
  const actualHash = createHash("sha256").update(archiveBytes).digest("hex");
  if (actualHash !== ARCHIVE_SHA256) {
    throw new Error(`Amazon Shaka archive SHA-256 mismatch: ${actualHash}`);
  }

  execFileSync("tar", ["-xzf", archivePath, "-C", temporaryDirectory], { stdio: "inherit" });
  const packageRoot = path.join(temporaryDirectory, "shaka-rel");
  await readFile(path.join(packageRoot, "scripts", "setup.sh"));
  await readFile(path.join(packageRoot, "shaka-patch", "0033-fix-DRM-Pass-keySystemAccess-by-reference-in-cloneDe.patch"));

  console.log("Applying Amazon's Vega patches and building Shaka Player...");
  const setupPath = path.join(packageRoot, "scripts", "setup.sh");
  const setupSource = await readFile(setupPath, "utf8");
  const patchCommand = 'git am "$PATCHES_DIR"/*.patch -3';
  if (!setupSource.includes(patchCommand)) {
    throw new Error("Amazon's Shaka setup script changed; review its patch application step.");
  }
  await writeFile(
    setupPath,
    setupSource.replace(
      patchCommand,
      'git config user.name "DRIFT Shaka Build"\ngit config user.email "shaka-build@drift.invalid"\n' + patchCommand,
    ),
  );
  execFileSync("bash", ["scripts/setup.sh"], {
    cwd: packageRoot,
    stdio: "inherit",
    env: process.env,
  });

  const builtRoot = path.join(packageRoot, "scripts", "shaka-player");
  const builtDist = path.join(builtRoot, "dist");
  await readFile(path.join(builtDist, "shaka-player.compiled.debug.js"));

  const generatedPolyfills = path.join(sourceRoot, "polyfills");
  await mkdir(generatedPolyfills, { recursive: true });
  for (const name of await readdir(path.join(packageRoot, "src", "polyfills"))) {
    if (name.endsWith(".ts")) {
      await copyFile(
        path.join(packageRoot, "src", "polyfills", name),
        path.join(generatedPolyfills, name),
      );
    }
  }

  await copyFile(
    path.join(packageRoot, "src", "PlayerInterface.ts"),
    path.join(sourceRoot, "PlayerInterface.ts"),
  );

  let playerSource = await readFile(
    path.join(packageRoot, "src", "shakaplayer", "ShakaPlayer.ts"),
    "utf8",
  );
  const staleVersion = 'const playerVersion: string = "4.8.5";';
  if (!playerSource.includes(staleVersion)) {
    throw new Error("The Amazon Shaka wrapper version marker changed; review the native parser compatibility patch.");
  }
  playerSource = playerSource.replace(staleVersion, `const playerVersion: string = "${VERSION}";`);

  const codecPreference = `preferredVideoCodecs : [content.vcodec],
          preferredAudioCodecs : [content.acodec],`;
  if (!playerSource.includes(codecPreference)) {
    throw new Error("The Amazon Shaka codec preference block changed; review before adapting it.");
  }
  playerSource = playerSource.replace(
    codecPreference,
    `preferredVideoCodecs : content.vcodec ? [content.vcodec] : [],
          preferredAudioCodecs : content.acodec ? [content.acodec] : [],`,
  );

  await mkdir(shakaRoot, { recursive: true });
  await writeFile(path.join(shakaRoot, "ShakaPlayer.ts"), playerSource);
  await cp(builtDist, path.join(shakaRoot, "dist"), { recursive: true });
  await writeFile(markerPath, expectedMarker);
  console.log(`Amazon Vega Shaka Player ${VERSION} is ready for the Vega app build.`);
} finally {
  await rm(temporaryDirectory, { recursive: true, force: true });
}
