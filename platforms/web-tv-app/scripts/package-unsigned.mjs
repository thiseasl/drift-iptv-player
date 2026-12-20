import { createWriteStream } from "node:fs";
import { mkdir, readFile, readdir, stat, writeFile } from "node:fs/promises";
import { resolve } from "node:path";
import { spawn } from "node:child_process";
import { createGzip } from "node:zlib";
import { pipeline } from "node:stream/promises";
import { Readable } from "node:stream";

const platform = process.argv[2];
const hostedTvPlatforms = new Set(["vidaa", "whale", "titan"]);
if (platform !== "tizen" && platform !== "webos" && !hostedTvPlatforms.has(platform)) {
  throw new Error("Usage: node scripts/package-unsigned.mjs <tizen|webos|vidaa|whale|titan>");
}

const appRoot = process.cwd();
const repoRoot = resolve(appRoot, "../..");
const packageRoot = resolve(repoRoot, "platforms", platform, "package");
const outputRoot = resolve(repoRoot, "platforms", platform, "dist-unsigned");

await stat(resolve(packageRoot, "index.html"));
await mkdir(outputRoot, { recursive: true });

if (platform === "tizen") {
  const wgtPath = resolve(outputRoot, "DRIFT.wgt");
  await zipDirectory(packageRoot, wgtPath);
  process.stdout.write(`Created unsigned Tizen widget ${wgtPath}\n`);
} else if (platform === "webos") {
  const ipkPath = resolve(outputRoot, "com.drift.iptvplayer.webos_0.1.0_all.ipk");
  await writeWebOsIpk(packageRoot, ipkPath);
  process.stdout.write(`Created unsigned webOS package ${ipkPath}\n`);
} else {
  const zipPath = resolve(outputRoot, `DRIFT-${platform}.zip`);
  await zipDirectory(packageRoot, zipPath);
  process.stdout.write(`Created unsigned ${platform} TV app bundle ${zipPath}\n`);
}

async function zipDirectory(sourceDir, zipPath) {
  await run("zip", ["-r", "-X", zipPath, "."], sourceDir);
}

async function writeWebOsIpk(sourceDir, ipkPath) {
  const tempRoot = resolve(outputRoot, ".ipk-build");
  await mkdir(tempRoot, { recursive: true });
  const dataTar = resolve(tempRoot, "data.tar");
  const controlTar = resolve(tempRoot, "control.tar");
  const debianBinary = resolve(tempRoot, "debian-binary");
  await writeFile(debianBinary, "2.0\n");

  const appInfo = JSON.parse(await readFile(resolve(sourceDir, "appinfo.json"), "utf8"));
  const installDir = `usr/palm/applications/${appInfo.id}`;
  const stagedApp = resolve(tempRoot, "data", installDir);
  await mkdir(stagedApp, { recursive: true });
  await copyTree(sourceDir, stagedApp);
  await run("tar", ["-cf", dataTar, "-C", resolve(tempRoot, "data"), "usr"]);

  const controlDir = resolve(tempRoot, "control");
  await mkdir(controlDir, { recursive: true });
  await writeFile(
    resolve(controlDir, "control"),
    [
      "Package: com.drift.iptvplayer.webos",
      "Version: 0.1.0",
      "Section: misc",
      "Priority: optional",
      "Architecture: all",
      "Maintainer: DRIFT",
      "Description: DRIFT IPTV Player webOS package",
      "",
    ].join("\n"),
  );
  await run("tar", ["-cf", controlTar, "-C", controlDir, "control"]);

  const dataGz = `${dataTar}.gz`;
  const controlGz = `${controlTar}.gz`;
  await gzipFile(dataTar, dataGz);
  await gzipFile(controlTar, controlGz);
  await writeArArchive(ipkPath, [
    { name: "debian-binary", path: debianBinary },
    { name: "control.tar.gz", path: controlGz },
    { name: "data.tar.gz", path: dataGz },
  ]);
}

async function copyTree(from, to) {
  for (const entry of await readdir(from, { withFileTypes: true })) {
    const source = resolve(from, entry.name);
    const target = resolve(to, entry.name);
    if (entry.isDirectory()) {
      await mkdir(target, { recursive: true });
      await copyTree(source, target);
    } else if (entry.isFile()) {
      await writeFile(target, await readFile(source));
    }
  }
}

async function gzipFile(source, destination) {
  await pipeline(Readable.from(await readFile(source)), createGzip(), createWriteStream(destination));
}

async function writeArArchive(archivePath, members) {
  const chunks = [Buffer.from("!<arch>\n")];
  for (const member of members) {
    const data = await readFile(member.path);
    const header = [
      member.name.padEnd(16, " "),
      "0".padEnd(12, " "),
      "0".padEnd(6, " "),
      "0".padEnd(6, " "),
      "100644".padEnd(8, " "),
      String(data.length).padEnd(10, " "),
      "`\n",
    ].join("");
    chunks.push(Buffer.from(header, "ascii"), data);
    if (data.length % 2 === 1) chunks.push(Buffer.from("\n"));
  }
  await writeFile(archivePath, Buffer.concat(chunks));
}

function run(command, args, cwd) {
  return new Promise((resolvePromise, reject) => {
    const child = spawn(command, args, { cwd, stdio: "inherit" });
    child.on("error", reject);
    child.on("exit", (code) => {
      if (code === 0) resolvePromise();
      else reject(new Error(`${command} ${args.join(" ")} failed with exit ${code}`));
    });
  });
}
