// Performance budgets of the game page: exact counts per rendered frame, read from the ?perf meter.
import { test, expect } from '@playwright/test';

async function startGame(page, query) {
  await page.goto(`/?lang=fr${query}`);
  await expect(page.locator('canvas')).toHaveCount(1, { timeout: 30000 }); // created once everything is loaded
}

/** @spec html5.perf::meter-off-by-default */
test('without ?perf, the page has no meter', async ({ page }) => {
  await startGame(page, '');
  await page.waitForTimeout(1000);

  expect(await page.evaluate(() => typeof window.rockfallerPerf)).toBe('undefined');
  await expect(page.locator('#perf-meter')).toHaveCount(0);
});

/** @spec html5.perf::meter-off-by-default */
test('with ?perf, the meter counts the rendered frames and their draw calls', async ({ page }) => {
  await startGame(page, '&perf');
  await page.waitForTimeout(2000);

  const frames = await page.evaluate(() => window.rockfallerPerf.frames.slice(-30));

  expect(frames.length).toBeGreaterThan(0);
  for (const frame of frames) expect(frame.drawCalls).toBeGreaterThan(0);
});

/** @spec html5.perf::meter-off-by-default */
test('with ?perf, the meter shows the rendered frames per second', async ({ page }) => {
  await startGame(page, '&perf');

  await expect(page.locator('#perf-meter')).toContainText(/\d+ images\/s/, { timeout: 5000 });
});

// A progress with level 5 unlocked: the game opens on the map (see src/server/progress/ProgressJson.hx).
const LEVEL_5_UNLOCKED = JSON.stringify({ version: 1, unlockedLevel: 5, bestScores: { 1: 5000, 2: 5000, 3: 5000, 4: 5000 },
  tutorialsSeen: [1, 2, 3, 4, 5], inventory: { pickaxes: 1, loots: {} } });
const LOGIN_CLOSE = [606, 60];
const LEVEL_5 = [318, 213];
const PLAY = [320, 692];
const GRID_CORNER = [184, 209];
const GRID_CELL = 54;
const MAX_DRAW_CALLS_IN_GAME = 30; // combos add blend mode breaks: up to 18 measured

/** Clicks the game at its own coordinates, whatever size the page shows its canvas at. */
async function clickGame(page, [x, y]) {
  const box = await page.locator('canvas').boundingBox();
  await page.mouse.click(box.x + x * box.width / 640, box.y + y * box.height / 768);
}

/** The meter's frames over the given time, from now. */
async function framesDuring(page, ms) {
  await page.evaluate(() => { window.rockfallerPerf.frames.length = 0; });
  await page.waitForTimeout(ms);
  return page.evaluate(() => window.rockfallerPerf.frames);
}

function expectNoRenderPass(frames, screen) {
  expect(frames.length, `${screen}: frames were rendered`).toBeGreaterThan(0);
  expect(Math.max(...frames.map((frame) => frame.renderTargetSwitches)), `${screen}: render target switches per frame`).toBe(0);
  expect(Math.max(...frames.map((frame) => frame.filtered)), `${screen}: filtered sprites`).toBe(0);
}

/** @spec html5.perf::no-render-pass-on-menus */
test('the map and the level popup draw without any render target switch', async ({ page }) => {
  await page.addInitScript((progress) => localStorage.setItem('rockfaller.progress', progress), LEVEL_5_UNLOCKED);
  await startGame(page, '&perf');
  await page.waitForTimeout(3000);
  await clickGame(page, LOGIN_CLOSE);
  await page.waitForTimeout(2000);

  expectNoRenderPass(await framesDuring(page, 1000), 'the map');

  await clickGame(page, LEVEL_5);
  await page.waitForTimeout(3000);
  expectNoRenderPass(await framesDuring(page, 1000), 'the level popup');
});

/** A masked sprite is a PixiJS filter: 2 render target switches each. Nothing else may switch. */
function expectOnlyMaskPasses(frames, screen) {
  expect(frames.length, `${screen}: frames were rendered`).toBeGreaterThan(0);
  for (const frame of frames) {
    expect(frame.renderTargetSwitches, `${screen}: render target switches with ${frame.masked} masked sprites`).toBeLessThanOrEqual(2 * frame.masked);
    expect(frame.drawCalls, `${screen}: draw calls`).toBeLessThanOrEqual(MAX_DRAW_CALLS_IN_GAME);
  }
}

/** @spec html5.perf::no-render-pass-in-game */
test('the tutorial draws without render target switches but for its mask', async ({ page }) => {
  await startGame(page, '&perf');
  await page.waitForTimeout(3000);

  expectOnlyMaskPasses(await framesDuring(page, 1000), 'the tutorial');
});

/** @spec html5.perf::no-render-pass-in-game */
test('a game of level 5 and its moves draw without any render target switch', async ({ page }) => {
  test.setTimeout(90000); // map, popup, game and moves: about 15 s on a GPU, more on the CI's software renderer
  await page.addInitScript((progress) => localStorage.setItem('rockfaller.progress', progress), LEVEL_5_UNLOCKED);
  await startGame(page, '&perf');
  await page.waitForTimeout(3000);
  await clickGame(page, LOGIN_CLOSE);
  await page.waitForTimeout(2000);
  await clickGame(page, LEVEL_5);
  await page.waitForTimeout(3000);
  for (let attempt = 0; attempt < 3; attempt++) { // the popup's button answers once its animation ends
    await clickGame(page, PLAY);
    await page.waitForTimeout(2000);
  }

  expectOnlyMaskPasses(await framesDuring(page, 1000), 'the game');

  await page.evaluate(() => { window.rockfallerPerf.frames.length = 0; });
  for (let move = 0; move < 6; move++) {
    await clickGame(page, [GRID_CORNER[0] + GRID_CELL * (1 + move % 4), GRID_CORNER[1] + GRID_CELL * (1 + Math.floor(move / 4))]);
    await page.waitForTimeout(500);
  }
  expectOnlyMaskPasses(await page.evaluate(() => window.rockfallerPerf.frames), 'the moves');
});

const TUTORIAL_OK = [281, 152];

/** @spec html5.perf::no-shader-while-playing */
test('no shader program is linked while playing, up to the tutorial spotlight', async ({ page }) => {
  await startGame(page, '&perf');
  await page.waitForTimeout(3000);
  await clickGame(page, TUTORIAL_OK); // the spotlight's mask
  await page.waitForTimeout(2000);

  const onPage = await page.evaluate(() => window.rockfallerPerf.frames.filter((frame) => !frame.offscreen));
  const linked = onPage.reduce((total, frame) => total + frame.programsLinked, 0);
  expect(onPage[0].at, 'the meter kept the first frames').toBeLessThan(onPage[onPage.length - 1].at);
  expect(linked, 'programs linked in the frames shown on the page').toBe(0);
});

/** @spec html5.perf::one-loop: PixiJS's interaction manager ran a second requestAnimationFrame loop */
test('the page runs one animation frame callback per screen refresh', async ({ page }) => {
  await startGame(page, '&perf');
  await page.waitForTimeout(2000);

  const refreshes = await page.evaluate(() => window.rockfallerPerf.callbacksPerRefresh.slice(-60));
  expect(Math.max(...refreshes.map((refresh) => refresh.callbacks))).toBe(1);
});

/** @spec html5.h2d::renderer-settings */
test('the renderer has no interaction manager, keeps its textures and draws an opaque canvas', async ({ page }) => {
  await startGame(page, '&perf');
  await page.waitForTimeout(1000);

  const settings = await page.evaluate(() => {
    const renderer = window.rockfallerPerf.renderer;
    return {
      interaction: 'interaction' in renderer.plugins && !!renderer.plugins.interaction,
      textureGcManual: renderer.textureGC.mode === PIXI.GC_MODES.MANUAL,
      canvasAlpha: renderer.gl.getContextAttributes().alpha,
    };
  });

  expect(settings).toEqual({ interaction: false, textureGcManual: true, canvasAlpha: false });
});
