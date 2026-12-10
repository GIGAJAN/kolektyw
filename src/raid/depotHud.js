// Depot raid HUD: the health bar for baton blows (no label), the guard's subtitles
// (only when the settings turn them on, and only for lines within speech range), his prompt
// ("E — zapłać 40…"), the red edge when a blow lands and the "ZŁAPANY" / "POBITY" flash.
// The stealth eye (replaces the HAŁAS / WIDOCZNOŚĆ bars) is shared by every raid place: stealthEye.js.
// Built from JavaScript, shown only while you're in the depot.
import { settings } from '../ui/settings.js';

const HTML = `
<div style="position:fixed;top:146px;left:16px;width:170px;height:5px;background:#2b2d27;border:1px solid #5a4632;pointer-events:none">
  <div data-health style="height:100%;width:100%;background:#8fa06a;transition:width .15s"></div>
</div>
<div data-hurt style="position:fixed;inset:0;pointer-events:none;opacity:0;transition:opacity .35s;background:radial-gradient(ellipse at center,rgba(120,20,10,0) 35%,rgba(150,20,10,.8) 100%)"></div>
<div style="position:fixed;bottom:92px;left:50%;transform:translateX(-50%);width:min(760px,90vw);text-align:center;pointer-events:none;font:13px/1.4 monospace">
  <div data-who style="font-size:11px;color:#9a8a4e;letter-spacing:2px;margin-bottom:4px"></div>
  <div data-ru style="font-size:20px;color:#ffe3a8;text-shadow:0 0 8px #000"></div>
  <div data-pl style="font-size:13px;color:#8e8a7c;margin-top:4px"></div>
</div>
<div data-prompt style="position:fixed;bottom:46px;left:50%;transform:translateX(-50%);background:#1a1c18;border:1px solid #9a8a4e;padding:10px 18px;color:#ffe3a8;font:13px/1.4 monospace;display:none;pointer-events:none"></div>
<div data-protect style="position:fixed;top:92px;left:50%;transform:translateX(-50%);color:#9a8a4e;font:12px/1.4 monospace;letter-spacing:1px;text-shadow:0 0 6px #000;display:none;pointer-events:none"></div>
<div data-caught style="position:fixed;inset:0;z-index:2;background:rgba(60,18,12,.55);display:none;align-items:center;justify-content:center;font:34px/1 monospace;letter-spacing:6px;color:#ffd9c0;pointer-events:none">ZŁAPANY</div>`;

export function createDepotHud() {
  const root = document.createElement('div');
  root.innerHTML = HTML;
  root.style.display = 'none';
  document.body.appendChild(root);
  const el = (name) => root.querySelector(`[data-${name}]`);
  const ui = { who: el('who'), ru: el('ru'), pl: el('pl'), prompt: el('prompt'), caught: el('caught'),
    health: el('health'), hurt: el('hurt'), protect: el('protect') };
  let subTimer = 0;
  let protectLeft = 0; // s of paid-for peace left (the line counts down by itself between updates from the depot)
  let noticeTimer = 0; // while > 0, a notice owns the prompt box (the guard can't overwrite it)

  const clearSubs = () => { ui.who.textContent = ''; ui.ru.textContent = ''; ui.pl.textContent = ''; };

  return {
    show(visible) {
      root.style.display = visible ? 'block' : 'none';
      if (!visible) { clearSubs(); noticeTimer = 0; protectLeft = 0; this.drawProtect(); this.prompt(''); this.caught(false); }
    },
    // A guard says something: big Russian line, Polish underneath.
    say({ ru, pl, name }) {
      if (!settings.subtitles) return; // off by default: the bubbles over the guards' heads are enough
      ui.who.textContent = name.full.toUpperCase();
      ui.ru.textContent = ru;
      ui.pl.textContent = pl;
      subTimer = 3.6;
    },
    prompt(text) {
      if (noticeTimer > 0) return;
      ui.prompt.style.display = text ? 'block' : 'none';
      if (text) ui.prompt.textContent = text;
    },
    // A message for the player that stays up for a moment, e.g. "not enough money".
    notice(text) {
      noticeTimer = 2.5;
      ui.prompt.style.display = 'block';
      ui.prompt.textContent = text;
    },
    // sub: a second, smaller line (the handcuffs: "Dostałeś wezwanie na milicję").
    caught(on, text = 'ZŁAPANY', sub = '') {
      ui.caught.style.display = on ? 'flex' : 'none';
      ui.caught.style.flexDirection = 'column';
      ui.caught.style.background = sub ? 'rgba(10,12,18,.8)' : 'rgba(60,18,12,.55)';   // cuffed: cold and dark, not the red of a beating
      if (!on) return;
      ui.caught.textContent = text;
      if (sub) {
        const line = document.createElement('div');
        line.style.cssText = 'font-size:15px;letter-spacing:2px;margin-top:18px;color:#cdb98a';
        line.textContent = sub;
        ui.caught.appendChild(line);
      }
    },
    // "Przymykają oko: 24 s" while the guards are paid off (#248). 0 hides it.
    protect(secs) { protectLeft = Math.max(0, secs); this.drawProtect(); },
    drawProtect() {
      ui.protect.style.display = protectLeft > 0 ? 'block' : 'none';
      if (protectLeft > 0) ui.protect.textContent = `Przymykają oko: ${Math.ceil(protectLeft)} s`;
    },
    health(percent) { ui.health.style.width = `${percent}%`; },
    // A baton blow landed: the screen edges flash red for a moment.
    hurt() {
      ui.hurt.style.opacity = 1;
      setTimeout(() => { ui.hurt.style.opacity = 0; }, 120);
    },
    update(dt) {
      if (subTimer > 0) {
        subTimer -= dt;
        if (subTimer <= 0) clearSubs();
      }
      if (noticeTimer > 0) noticeTimer -= dt;
      if (protectLeft > 0) { protectLeft -= dt; this.drawProtect(); }
    },
  };
}
