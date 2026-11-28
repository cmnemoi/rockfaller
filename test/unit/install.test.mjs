import assert from "node:assert/strict";
import test from "node:test";
import { installOffer } from "../../web/game/install.mjs";

const BROWSER = { installed: false, ios: false, promptReady: false, closed: false };

/** @spec pwa::install-button */
test("when the browser can install the game, the game offers its button", () => {
  assert.equal(installOffer({ ...BROWSER, promptReady: true }), "button");
});

/** @spec pwa::install-button: Safari on iOS has no prompt, only its Share menu */
test("on an iPhone, the game shows the steps of the Share menu", () => {
  assert.equal(installOffer({ ...BROWSER, ios: true }), "ios-steps");
});

/** @spec pwa::install-button */
test("once installed, or once the player closed the offer, nothing is offered", () => {
  assert.equal(installOffer({ ...BROWSER, promptReady: true, installed: true }), null);
  assert.equal(installOffer({ ...BROWSER, ios: true, installed: true }), null);
  assert.equal(installOffer({ ...BROWSER, promptReady: true, closed: true }), null);
});

/** @spec pwa::install-button */
test("a browser that cannot install the game offers nothing", () => {
  assert.equal(installOffer(BROWSER), null);
});
