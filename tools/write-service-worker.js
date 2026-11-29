// Writes the service worker of the built site (dist/web/sw.js): the list of the files it keeps for offline play,
// each with the revision of its content, then web/game/sw.js. Run by `mise run web`, after the game is built.
// @spec pwa::offline
import { createHash } from "node:crypto";
import { readdir, readFile, writeFile } from "node:fs/promises";
import { join, relative, sep } from "node:path";
import { fileURLToPath } from "node:url";

const SITE = "dist/web";
const WORKER = "sw.js";
const WORKER_SOURCE = "web/game/sw.js";
/** The worker does not keep itself; the screenshots are for the install dialog, online; the demo is the tests' only. */
const NOT_KEPT = [WORKER, "screenshots/", "demo/"];
const REVISION_LENGTH = 16;

/** The files the service worker keeps, by their address from the root, and the version they make together. */
export async function precacheList(site) {
  const files = [];
  for (const path of (await readdir(site, { recursive: true, withFileTypes: true })).filter((entry) => entry.isFile())) {
    const url = relative(site, join(path.parentPath, path.name)).split(sep).join("/");
    if (NOT_KEPT.some((excluded) => url === excluded || url.startsWith(excluded))) continue;
    files.push({ url, revision: revisionOf(await readFile(join(site, url))) });
  }
  files.sort((first, second) => (first.url < second.url ? -1 : 1));
  return { version: revisionOf(files.map((file) => `${file.url} ${file.revision}`).join("\n")), files };
}

function revisionOf(content) {
  return createHash("sha256").update(content).digest("hex").slice(0, REVISION_LENGTH);
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const { version, files } = await precacheList(SITE);
  const header = `const VERSION = ${JSON.stringify(version)};\nconst PRECACHE = ${JSON.stringify(files, null, 0)};\n\n`;
  await writeFile(join(SITE, WORKER), header + (await readFile(WORKER_SOURCE, "utf8")));
  console.log(`${SITE}/${WORKER}: version ${version}, ${files.length} files`);
}
