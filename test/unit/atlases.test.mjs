import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import test from "node:test";
import { inflateSync } from "node:zlib";

const ATLASES = new URL("../../res/atlases/", import.meta.url);

/** The PNG's decompressed rows: filter bytes and pixels. Fully transparent RGBA rows are all zeros. */
function pngRows(file) {
  const png = readFileSync(file);
  const compressed = [];
  for (let offset = 8; offset < png.length;) {
    const length = png.readUInt32BE(offset);
    if (png.toString("ascii", offset + 4, offset + 8) === "IDAT") compressed.push(png.subarray(offset + 8, offset + 8 + length));
    offset += 12 + length;
  }
  return inflateSync(Buffer.concat(compressed));
}

/** The archive lacked fx.png and fx2.png, and blank stand-ins hid every effect */
test("every atlas image has visible pixels", () => {
  for (const name of readdirSync(ATLASES).filter((file) => file.endsWith(".png"))) {
    assert.ok(pngRows(new URL(name, ATLASES)).some((byte) => byte !== 0), `${name} is blank`);
  }
});
