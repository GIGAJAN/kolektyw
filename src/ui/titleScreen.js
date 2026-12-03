// The title screen: the game's own scene (foggy, static) behind a dark vignette, "ZŁOMIARZ" with a
// copper rule, and the buttons Kontynuuj / Nowa gra / Ustawienia / Autorzy.
// Shown on the first page load, and again from the pause menu's "Menu główne". Debug starts (?debug) skip it.
import { state, hasSave } from '../state.js';
import { DEBUG } from '../debug.js';
import { audioContext } from '../audio/audio.js';
import { layer, menuButton, COLORS } from './menuKit.js';
import { openSettings, applySettings, installInvertY } from './settings.js';
import { openCredits } from './credits.js';
import { onMainMenu, setPausePanelHidden, resumeGame } from './pauseMenu.js';

const SKIP_KEY = 'zlomiarz-skip-title'; // set right before the page reloads for "Nowa gra", so the title doesn't come back

export function initTitleScreen({ camera }) {
  applySettings();
  installInvertY(camera);
  onMainMenu(() => show(true));

  let skip = false;
  try { skip = sessionStorage.getItem(SKIP_KEY) === '1'; sessionStorage.removeItem(SKIP_KEY); } catch { /* fine */ }
  if (!DEBUG && !skip) show(false);
}

let el = null;

// fromGame: opened from the pause menu (there is a game in progress, saved or not).
function show(fromGame) {
  el?.remove();
  setPausePanelHidden(true);
  el = layer(30);
  el.style.background = 'radial-gradient(ellipse at center, rgba(10,10,8,.35) 0%, rgba(10,10,8,.8) 60%, rgba(5,5,4,.97) 100%)';
  el.style.gap = '12px';

  const title = document.createElement('div');
  title.textContent = 'ZŁOMIARZ';
  title.style.cssText = `font:bold 72px monospace;letter-spacing:14px;color:${COLORS.text};text-shadow:0 0 18px #000,0 0 40px #000;margin-right:-14px;`;
  const rule = document.createElement('div');
  rule.style.cssText = `width:min(420px,70vw);height:3px;background:${COLORS.copper};box-shadow:0 0 12px rgba(200,117,51,.5);`;
  const sub = document.createElement('div');
  sub.textContent = 'Winda kosmiczna ze złomu';
  sub.style.cssText = 'font:16px monospace;letter-spacing:4px;opacity:.8;margin:2px 0 22px;text-shadow:0 0 8px #000;text-transform:uppercase;';
  el.append(title, rule, sub);

  const menu = document.createElement('div');
  menu.style.cssText = 'display:flex;flex-direction:column;gap:10px;align-items:center;';
  el.appendChild(menu);

  const close = () => {
    el.remove(); el = null;
    setPausePanelHidden(false);
    audioContext()?.resume(); // browsers keep sound off until a click: this click is that click
    resumeGame(); // grabs the mouse (or falls back to drag mode), exactly like the old "click to play"
  };
  const saved = fromGame || hasSave();

  function home() {
    menu.replaceChildren();
    if (saved) {
      const money = Math.round(state.money).toLocaleString('pl-PL');
      menu.appendChild(menuButton('Kontynuuj', close, { primary: true, sub: `dzień ${state.day} · ${money} rub.` }));
    }
    menu.appendChild(menuButton('Nowa gra', saved ? confirmNew : close, { primary: !saved }));
    menu.appendChild(menuButton('Ustawienia', () => openSettings(40)));
    menu.appendChild(menuButton('Autorzy', () => openCredits(40)));
  }

  function confirmNew() {
    menu.replaceChildren();
    const q = document.createElement('div');
    q.textContent = 'Na pewno? Zapis zostanie usunięty.';
    q.style.cssText = `font-size:16px;color:${COLORS.brass};margin-bottom:6px;text-shadow:0 0 8px #000;`;
    menu.append(
      q,
      menuButton('Tak, zacznij od nowa', () => {
        // The page reloads with ?newgame (state.js wipes the save), without the title screen coming back.
        try { sessionStorage.setItem(SKIP_KEY, '1'); } catch { /* fine */ }
        location.href = location.pathname + '?newgame';
      }, { primary: true }),
      menuButton('Wróć', home),
    );
  }

  home();
  document.body.appendChild(el);
}
