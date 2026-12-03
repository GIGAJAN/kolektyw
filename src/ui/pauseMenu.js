// The pause screen (replaces the plain "click to play" overlay): Wznów, Ustawienia, Menu główne.
// It is shown by playerControls.js whenever the mouse is not grabbed. Clicking anywhere on the dark
// background also resumes (playerControls.js listens for that click on the returned element).
import { menuButton, COLORS } from './menuKit.js';
import { openSettings } from './settings.js';
import { autosave } from './savedFlash.js';
import { openLobby } from '../net/lobby.js';

let panel = null;
let overlay = null;
let toMainMenu = () => {};

// What "Menu główne" does (set by the title screen, which owns that screen).
export function onMainMenu(fn) { toMainMenu = fn; }

// The title screen hides the pause buttons while it is up (it sits on top and is the menu then).
export function setPausePanelHidden(hidden) { if (panel) panel.style.visibility = hidden ? 'hidden' : 'visible'; }

// "Click" the pause screen: playerControls tries to grab the mouse (or falls back to drag mode).
export function resumeGame() { overlay?.click(); }

export function createPauseMenu() {
  overlay = document.createElement('div');
  overlay.style.cssText = `position:fixed;inset:0;z-index:5;display:flex;align-items:center;justify-content:center;
    cursor:pointer;background:rgba(10,10,8,.6);color:${COLORS.text};font:15px/1.5 monospace;text-align:center;user-select:none;`;
  panel = document.createElement('div');
  panel.style.cssText = 'display:flex;flex-direction:column;align-items:center;gap:10px;';
  const heading = document.createElement('div');
  heading.textContent = 'PAUZA';
  heading.style.cssText = `font:bold 26px monospace;letter-spacing:6px;color:${COLORS.brass};margin-bottom:6px;`;
  const keys = document.createElement('div');
  keys.style.cssText = 'font-size:13px;opacity:.8;margin-top:10px;';
  keys.innerHTML = 'W A S D – chodzenie · Shift – bieg · mysz – rozglądanie<br>F – podnieś / użyj · R – sprawdź kabel · L – latarka · Esc – pauza<br>C – kucanie · V – leżenie (czołganie) · Spacja – skok · F przy drabinie – wspinaczka, przy oknie / niskim płocie – przełaź, przy drzwiach – otwórz / zamknij (w kucki ciszej), przy szafie / szafce / wagonie – schowaj się · Alt – cichy chód · Alt+Enter – pełny ekran · Q / E – wychylenie · G – kiełbasa dla psa<br>I / Tab – plecak · M – dźwięk · N – muzyka';
  const click = document.createElement('div');
  click.textContent = 'KLIKNIJ, ŻEBY WRÓCIĆ';
  click.style.cssText = 'font-size:12px;letter-spacing:2px;opacity:.6;margin-top:4px;';
  panel.append(
    heading,
    menuButton('Wznów', () => resumeGame(), { primary: true }),
    menuButton('Ustawienia', () => openSettings()),
    menuButton('Gra ze znajomymi', () => openLobby()),
    menuButton('Menu główne', () => { autosave(); toMainMenu(); }),
    keys, click,
  );
  overlay.appendChild(panel);
  document.body.appendChild(overlay);
  return overlay;
}
