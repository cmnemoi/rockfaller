// The game as an application: installable from the browser, and playable offline.
import { test, expect } from '@playwright/test';

/** The manifest the game page links to, and its address. */
async function readManifest(page) {
  await page.goto('/');
  const href = await page.locator('link[rel="manifest"]').getAttribute('href');
  const url = new URL(href, page.url()).href;
  return { url, manifest: await (await page.request.get(url)).json() };
}

/** @spec pwa::installable */
test('the game declares itself an application that opens at the root', async ({ page }) => {
  const { manifest } = await readManifest(page);

  expect(manifest).toMatchObject({ id: '/', start_url: '/', scope: '/', name: 'Rockfaller Journey', short_name: 'Rockfaller' });
  expect(['standalone', 'fullscreen']).toContain(manifest.display);
});

/** @spec pwa::installable */
test('the application has icons of 192 and 512 px, for any shape and maskable', async ({ page }) => {
  const { url, manifest } = await readManifest(page);

  for (const purpose of ['any', 'maskable']) {
    for (const size of [192, 512]) {
      const icon = manifest.icons.find((candidate) => candidate.sizes === `${size}x${size}` && (candidate.purpose ?? 'any') === purpose);
      expect(icon, `${purpose} icon of ${size} px`).toBeDefined();
      const loaded = await page.evaluate((src) => new Promise((resolve) => {
        const image = new Image();
        image.onload = () => resolve(image.naturalWidth);
        image.onerror = () => resolve(0);
        image.src = src;
      }), new URL(icon.src, url).href);
      expect(loaded, `${icon.src} is a ${size} px image`).toBe(size);
    }
  }
});

/** @spec pwa::installable */
test('iPhones get an icon for the home screen', async ({ page, request }) => {
  await page.goto('/');
  const href = await page.locator('link[rel="apple-touch-icon"]').getAttribute('href');

  expect((await request.get(new URL(href, page.url()).href)).ok()).toBe(true);
});

/** @spec pwa::offline */
test('after a first visit, the game starts and plays without network', async ({ page, context }) => {
  const errors = [];
  page.on('pageerror', (error) => errors.push(error.message));
  await page.goto('/?lang=fr');
  await page.evaluate(() => navigator.serviceWorker.ready);

  await context.setOffline(true);
  await page.reload();

  await expect(page.locator('.loading')).toHaveCount(0, { timeout: 30000 });
  await expect(page.locator('canvas')).toHaveCount(1);
  await page.waitForTimeout(3000); // the preloader's steps, then the first screen
  expect(errors).toEqual([]);
});

/** The canvas's box once the game shows, in a window of the given size. */
async function canvasBoxIn(page, viewport) {
  await page.setViewportSize(viewport);
  await page.goto('/?lang=fr');
  await expect(page.locator('canvas')).toHaveCount(1, { timeout: 30000 });
  return page.locator('canvas').boundingBox();
}

/** @spec pwa::fits-the-screen */
test('on a phone, the game takes the whole width, without scrolling', async ({ page }) => {
  const box = await canvasBoxIn(page, { width: 390, height: 844 });

  expect(box.width).toBeCloseTo(390, 0);
  expect(box.height).toBeCloseTo(390 * 768 / 640, 0);
  expect(await page.evaluate(() => document.scrollingElement.scrollHeight)).toBeLessThanOrEqual(844);
});

/** @spec pwa::fits-the-screen */
test('in a landscape window, the game takes the whole height, centred', async ({ page }) => {
  const box = await canvasBoxIn(page, { width: 1280, height: 720 });

  expect(box.height).toBeCloseTo(720, 0);
  expect(box.width).toBeCloseTo(600, 0);
  expect(box.x).toBeCloseTo((1280 - 600) / 2, 0);
});
