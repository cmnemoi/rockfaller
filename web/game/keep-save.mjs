// @spec pwa::save-kept

/** Asks the browser not to clear the save when it runs out of space, or after days without a visit (Safari).
 * A browser without the API, or a refusal, changes nothing. */
export function keepTheSave() {
  navigator.storage?.persist?.().catch(() => {});
}
