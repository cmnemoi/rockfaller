// The site's addresses: the PixiJS game at the root, the Flash version under /flash/.
import { test, expect } from '@playwright/test';

/** @spec pwa::old-address-redirects */
test('the old address of the game opens it at the root, in the language its link asked for', async ({ page }) => {
  await page.goto('/pixi/game.html?lang=en');

  await expect(page).toHaveURL('/?lang=en');
  await expect(page.locator('canvas')).toHaveCount(1, { timeout: 30000 });
});

/** @spec pwa::game-at-root */
test('the Flash version stays playable under /flash/', async ({ request }) => {
  for (const file of ['/flash/', '/flash/rockfaller.swf', '/flash/ruffle/ruffle.js']) {
    expect((await request.get(file)).status(), file).toBe(200);
  }
});
