// The service worker (sw.js), seen from the page: it keeps the game playable offline (docs/specs/site/14-pwa.md).

const SKIP_WAITING = "skipWaiting";
/** If the waiting version does not take over by then, the game starts on the current one. */
const TAKEOVER_TIMEOUT_MS = 3000;

/**
 * Registers the service worker, before the game starts. A version downloaded during an earlier visit takes over
 * now, by reloading the page: the game has not started yet, so no game is cut short.
 * @spec pwa::offline
 * @spec pwa::update-between-games
 */
export async function startOnLatestVersion() {
  // The dev server (Vite) rebuilds the game on every change: a kept copy would hide them.
  if (!("serviceWorker" in navigator) || import.meta.hot) return;
  try {
    const registration = await navigator.serviceWorker.register("sw.js");
    checkForUpdatesWhenShown(registration);
    if (registration.waiting && navigator.serviceWorker.controller) await takeOver(registration.waiting);
  } catch (error) {
    console.warn("the game will not be kept for offline play:", error);
  }
}

/** A game left open for days still downloads new versions, for its next launch. */
function checkForUpdatesWhenShown(registration) {
  document.addEventListener("visibilitychange", () => {
    if (document.visibilityState === "visible") registration.update().catch(() => {});
  });
}

function takeOver(waiting) {
  return new Promise((resolve) => {
    const reload = () => location.reload();
    navigator.serviceWorker.addEventListener("controllerchange", reload, { once: true });
    waiting.postMessage(SKIP_WAITING);
    setTimeout(() => {
      // Too late: the game starts now, and must not reload during a game.
      navigator.serviceWorker.removeEventListener("controllerchange", reload);
      resolve();
    }, TAKEOVER_TIMEOUT_MS);
  });
}
