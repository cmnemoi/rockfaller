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

  await expect(page.locator('canvas')).toHaveCount(1, { timeout: 30000 }); // created once everything is loaded
  await page.waitForTimeout(3000); // the preloader's steps, then the first screen
  expect(errors).toEqual([]);
});

/** The canvas's box once the game shows, in a window of the given size. */
async function canvasBoxIn(page, viewport) {
  await page.setViewportSize(viewport);
  await page.goto('/?lang=fr');
  await expect(page.locator('#game canvas')).toHaveCount(1, { timeout: 30000 });
  return page.locator('#game canvas').boundingBox();
}

/** @spec pwa::original-page */
test('the game shows in Motion-Twin\'s page, with its menu and its flags, where Ruffle was', async ({ page }) => {
  const box = await canvasBoxIn(page, { width: 1280, height: 720 });

  await expect(page.getByRole('link', { name: 'Jouer' })).toBeVisible();
  await expect(page.getByRole('img', { name: 'English' })).toBeVisible();
  expect(box.width / box.height).toBeCloseTo(640 / 768, 2);
  expect(box.y + box.height).toBeLessThanOrEqual(720);
});

/** @spec pwa::original-page: a flag reloads the game in its language */
test('a flag switches the game to its language', async ({ page }) => {
  await page.goto('/?lang=fr');

  await page.getByRole('link', { name: 'Deutsch' }).click();

  await expect(page).toHaveURL('/?lang=de');
  await expect(page.locator('html')).toHaveAttribute('lang', 'de');
  await expect(page.getByRole('link', { name: 'Spielen' })).toBeVisible();
});

/** @spec pwa::fits-the-screen */
test('on a phone, the game takes the width of the page, without scrolling sideways', async ({ page }) => {
  const box = await canvasBoxIn(page, { width: 390, height: 844 });

  expect(box.width).toBeCloseTo(390 - 2 * 16, 0);
  expect(await page.evaluate(() => document.scrollingElement.scrollWidth)).toBeLessThanOrEqual(390);
});

/** @spec pwa::install-button */
test('when the browser can install the game, a button offers it, and asks the browser', async ({ page }) => {
  await page.goto('/?lang=fr');
  await expect(page.locator('canvas')).toHaveCount(1, { timeout: 30000 }); // the page's scripts have all run
  await page.evaluate(() => {
    const offer = new Event('beforeinstallprompt', { cancelable: true });
    offer.prompt = () => { window.installPrompted = true; return Promise.resolve(); };
    offer.userChoice = Promise.resolve({ outcome: 'accepted' });
    window.dispatchEvent(offer);
  });

  await page.getByRole('button', { name: 'Installer' }).click();

  expect(await page.evaluate(() => window.installPrompted)).toBe(true);
  await expect(page.getByRole('button', { name: 'Installer' })).toHaveCount(0);
});

test.describe('on an iPhone', () => {
  test.use({ userAgent: 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Mobile/15E148 Safari/604.1' });

  /** @spec pwa::install-button */
  test('the game shows how to install it from the Share menu, until the player closes it', async ({ page }) => {
    await page.goto('/?lang=fr');
    await expect(page.getByText('Sur l’écran d’accueil')).toBeVisible();

    await page.getByRole('button', { name: 'Fermer' }).click();
    await page.reload();

    await expect(page.locator('canvas')).toHaveCount(1, { timeout: 30000 });
    await expect(page.getByText('Sur l’écran d’accueil')).toHaveCount(0);
  });
});

/** @spec pwa::save-kept */
test('the game asks to keep its save, and leaves the screen to the device', async ({ page }) => {
  await page.addInitScript(() => {
    window.asked = [];
    navigator.storage.persist = () => { window.asked.push('persist'); return Promise.resolve(true); };
    Object.defineProperty(navigator, 'wakeLock', { value: { request: (type) => {
      window.asked.push(`wakeLock ${type}`);
      return Promise.resolve({ addEventListener() {} });
    } } });
  });

  await page.goto('/?lang=fr');

  await expect.poll(() => page.evaluate(() => window.asked)).toContain('persist');
  await page.waitForTimeout(1000);
  expect(await page.evaluate(() => window.asked)).not.toContain('wakeLock screen');
});
