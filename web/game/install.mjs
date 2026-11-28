// The offer to install the game, over it: a button where the browser can install it, the steps of the Share menu
// on iPhone and iPad. It shows until the player starts playing, at each launch, until installed or closed.
// @spec pwa::install-button

const TEXTS = {
  fr: { install: "Installer", iosSteps: "Pour installer le jeu : Partager, puis « Sur l’écran d’accueil ».", close: "Fermer" },
  en: { install: "Install", iosSteps: "To install the game: Share, then “Add to Home Screen”.", close: "Close" },
  es: { install: "Instalar", iosSteps: "Para instalar el juego: Compartir y luego «Agregar a inicio».", close: "Cerrar" },
  de: { install: "Installieren", iosSteps: "Zum Installieren: Teilen, dann „Zum Home-Bildschirm“.", close: "Schließen" },
  it: { install: "Installa", iosSteps: "Per installare il gioco: Condividi, poi «Aggiungi alla schermata Home».", close: "Chiudi" },
  pt: { install: "Instalar", iosSteps: "Para instalar o jogo: Compartilhar e depois «Adicionar à Tela de Início».", close: "Fechar" },
};
const CLOSED_KEY = "rockfaller.installOfferClosed";

/** What to offer: the browser's install button, the iOS steps, or nothing. */
export function installOffer({ installed, ios, promptReady, closed }) {
  if (installed || closed) return null;
  if (promptReady) return "button";
  if (ios) return "ios-steps";
  return null;
}

/** Shows the offer that fits this browser, in the game's language, and follows what the browser says. */
export function offerInstall(language) {
  const texts = TEXTS[language] ?? TEXTS.en;
  let installPrompt = null;
  let playing = false;
  let shown = null;

  const show = () => {
    shown?.remove();
    shown = null;
    if (playing) return;
    const offer = installOffer({ installed: isInstalled(), ios: isIos(), promptReady: installPrompt != null, closed: wasClosed() });
    if (offer == null) return;
    shown = offer === "button" ? installButton() : iosSteps();
    shown.append(closeButton());
    document.body.append(shown);
  };

  const installButton = () => {
    const button = element("button", "install-action", texts.install);
    button.addEventListener("click", async () => {
      const prompt = installPrompt;
      installPrompt = null; // the browser's prompt shows once
      show();
      await prompt.prompt();
    });
    return element("div", "install", button);
  };
  const iosSteps = () => element("div", "install", element("p", "install-steps", texts.iosSteps));
  const closeButton = () => {
    const button = element("button", "install-close", "×");
    button.setAttribute("aria-label", texts.close);
    button.addEventListener("click", () => {
      rememberClosed();
      show();
    });
    return button;
  };

  window.addEventListener("beforeinstallprompt", (event) => {
    event.preventDefault(); // the game offers it in its own way
    installPrompt = event;
    show();
  });
  window.addEventListener("appinstalled", () => {
    installPrompt = null;
    show();
  });
  // The offer covers a corner of the game: it goes once the player plays.
  document.addEventListener("pointerdown", (event) => {
    if (event.target instanceof HTMLCanvasElement) {
      playing = true;
      show();
    }
  });
  show();
}

function element(tag, className, content) {
  const created = document.createElement(tag);
  created.className = className;
  created.append(content);
  return created;
}

function isInstalled() {
  return matchMedia("(display-mode: standalone), (display-mode: fullscreen)").matches || navigator.standalone === true;
}

/** iPadOS presents itself as a Mac, but a Mac has no touch screen. */
function isIos() {
  return /iPhone|iPad|iPod/.test(navigator.userAgent) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1);
}

// Storage can be blocked (private window, cleared site data): the offer then shows again at the next launch.
function wasClosed() {
  try { return localStorage.getItem(CLOSED_KEY) != null; } catch { return false; }
}
function rememberClosed() {
  try { localStorage.setItem(CLOSED_KEY, "1"); } catch {}
}
