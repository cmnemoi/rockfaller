import assert from "node:assert/strict";
import { mkdtemp, mkdir, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";
import { precacheList } from "../../tools/write-service-worker.mjs";

async function siteWith(files) {
  const site = await mkdtemp(join(tmpdir(), "site-"));
  for (const [path, content] of Object.entries(files)) {
    await mkdir(join(site, path, ".."), { recursive: true });
    await writeFile(join(site, path), content);
  }
  return site;
}

/** @spec pwa::offline */
test("every file of the site is kept, by its address from the root", async () => {
  const site = await siteWith({ "index.html": "<!doctype html>", "assets/design.png": "png", "sfx/WIN.mp3": "mp3" });

  const { files } = await precacheList(site);

  assert.deepEqual(files.map((file) => file.url), ["assets/design.png", "index.html", "sfx/WIN.mp3"]);
});

/** @spec pwa::offline: the worker does not keep itself, nor what is useless offline */
test("the service worker, the install dialog's screenshots and the tests' demo are not kept", async () => {
  const site = await siteWith({ "index.html": "", "sw.js": "", "screenshots/narrow-map.jpg": "", "demo/main.js": "" });

  const { files } = await precacheList(site);

  assert.deepEqual(files.map((file) => file.url), ["index.html"]);
});

/** @spec pwa::update-between-games: an update downloads only the files that changed */
test("a file's revision changes with its content only", async () => {
  const before = await precacheList(await siteWith({ "game.js": "v1", "pixi.min.js": "pixi" }));
  const after = await precacheList(await siteWith({ "game.js": "v2", "pixi.min.js": "pixi" }));

  assert.notEqual(after.files[0].revision, before.files[0].revision);
  assert.equal(after.files[1].revision, before.files[1].revision);
  assert.notEqual(after.version, before.version);
});
