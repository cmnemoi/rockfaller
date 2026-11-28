// What a game needs from the device, asked at launch; a browser without these APIs, or a refusal, changes nothing.
// @spec pwa::save-kept

/** Asks the browser not to clear the save when it runs out of space, or after days without a visit (Safari). */
export function keepTheSave() {
  navigator.storage?.persist?.().catch(() => {});
}

/** Keeps the screen on while the game shows: the browser drops the lock when the page hides, so it is asked again. */
export function keepTheScreenOn() {
  if (!("wakeLock" in navigator)) return;
  const request = () => {
    if (document.visibilityState === "visible") navigator.wakeLock.request("screen").catch(() => {});
  };
  document.addEventListener("visibilitychange", request);
  request();
}
