// Cable stripping minigame: a 2D screen over the 3D game.
// Hold the left mouse button and drag the knife along the cable. The height of
// the mouse is how deep you cut. Keep the knife tip inside the wavy band:
//   too shallow -> the insulation stays on (that slice gives less copper)
//   too deep    -> you nick the copper (too many nicks = lower grade)
//
//   openStrippingMinigame({ itemId }) -> Promise<{ grade, quality, yieldMult } | null>
//   grade: 'bright' | 'nicked', quality: 0..1 (share of perfect slices),
//   yieldMult: 0..1 (how much of the copper you actually got off). null = cancelled (Esc).
import { STRIPPING } from '../data/minigames.js';
import { processCable } from '../cellar/processing.js';
import { removeMetal } from '../state.js';
import { effectsOf } from '../cellar/upgrades.js';

const W = 640, H = 300;
const X0 = 40, X1 = 540;          // where the cable starts and ends on the canvas
const Y_MIN = 50, Y_MAX = 250;    // mouse height range that maps to depth 0..1
const CY = 150;                   // the cable's centre line
// Moodboard colours
const C = { text: '#e8dfc8', copper: '#c87533', good: '#9fdc7a', warm: '#ffe3a8', rust: '#8a4a35',
  grey: '#8f8d84', dark: '#14160f', panel: '#2b2d27' };

let active = null; // only one minigame at a time

export function openStrippingMinigame({ itemId }) {
  if (active) return Promise.resolve(null);
  return new Promise((resolve) => { active = createGame(itemId, resolve); });
}

// Turns one cable into metal using the minigame result: bright copper for a clean cut,
// burnt copper (lower price) if nicked, and less copper if some insulation stayed on.
// Returns the metal you got, like processCable does.
export function stripWithResult(itemId, result) {
  const copperAs = result.grade === 'bright' ? 'copper_bright' : 'copper_burnt';
  const got = processCable(itemId, 1, copperAs);
  if (got[copperAs]) {
    const lost = got[copperAs] * (1 - result.yieldMult);
    if (lost > 0 && removeMetal(copperAs, lost)) got[copperAs] -= lost;
  }
  return got;
}

// Closes the minigame from outside (e.g. the player left the cellar). Resolves as cancelled.
export function cancelStrippingMinigame() {
  active?.finish(null);
}

function createGame(itemId, resolve) {
  const cfg = { ...STRIPPING.default, ...STRIPPING.byItem[itemId] };
  // A better bench tool (data/upgrades.js) widens the good band and speeds the knife up.
  const tool = effectsOf('strippingBench').minigame ?? { bandMult: 1, speedMult: 1 };
  cfg.sweetWidth = Math.min(0.6, cfg.sweetWidth * tool.bandMult);
  cfg.seconds /= tool.speedMult;
  const n = STRIPPING.segments;
  const phase = Math.random() * Math.PI * 2;
  // Where the middle of the good band is, at position t (0..1) along the cable.
  const centre = (t) => 0.5 + cfg.wobble * Math.sin(Math.PI * 2 * STRIPPING.waves * t + phase);
  const zoneAt = (depth, t) => {
    const c = centre(t), half = cfg.sweetWidth / 2;
    return depth < c - half ? 'shallow' : depth > c + half ? 'deep' : 'good';
  };

  const root = buildDom();
  const canvas = root.querySelector('canvas');
  const ctx = canvas.getContext('2d');
  document.body.appendChild(root);
  document.exitPointerLock?.(); // give the mouse back

  const slices = new Array(n).fill(null); // null (not cut yet) | 'good' | 'shallow' | 'deep'
  const speed = (X1 - X0) / cfg.seconds;   // knife can't move faster than this (px/s)
  let knifeX = X0, depth = 0.3, pointerX = X0, held = false, ended = false, verdict = null;
  let last = performance.now(), raf = 0;

  const toCanvas = (e) => {
    const r = canvas.getBoundingClientRect();
    pointerX = (e.clientX - r.left) * (W / r.width);
    depth = Math.max(0, Math.min(1, ((e.clientY - r.top) * (H / r.height) - Y_MIN) / (Y_MAX - Y_MIN)));
  };

  // While open, nothing reaches the 3D game: keys and mouse are caught here first.
  const swallow = (e) => e.stopImmediatePropagation();
  const onKey = (e) => {
    if (e.code === 'Escape' && e.type === 'keydown') finish(null);
    swallow(e);
  };
  const onMouse = (e) => {
    if (e.type === 'mousemove') toCanvas(e);
    else if (e.type === 'mousedown' && e.button === 0) { toCanvas(e); held = true; }
    else if (e.type === 'mouseup' && e.button === 0) held = false;
    swallow(e);
  };
  const onBlur = () => { held = false; };
  const noMenu = (e) => e.preventDefault();
  const events = [
    ...['keydown', 'keyup'].map((t) => [t, onKey]),
    ...['mousedown', 'mouseup', 'mousemove'].map((t) => [t, onMouse]),
    ['blur', onBlur], ['contextmenu', noMenu],
  ];
  for (const [t, f] of events) window.addEventListener(t, f, true);

  function cutTo(newX) {
    // Judge every slice the knife just passed, at the depth it has right now.
    const from = Math.floor(((knifeX - X0) / (X1 - X0)) * n);
    const to = Math.min(n, Math.floor(((newX - X0) / (X1 - X0)) * n));
    for (let i = Math.max(0, from); i < to; i++) slices[i] = zoneAt(depth, (i + 0.5) / n);
    knifeX = newX;
  }

  function tick(now) {
    const dt = Math.min(0.05, (now - last) / 1000);
    last = now;
    if (!ended && held && pointerX > knifeX) {
      cutTo(Math.min(pointerX, knifeX + speed * dt, X1));
      if (knifeX >= X1 - 0.01) complete();
    }
    draw();
    raf = requestAnimationFrame(tick);
  }

  function complete() {
    ended = true;
    held = false;
    const share = (z) => slices.filter((s) => s === z).length / n;
    const nicked = share('deep') > STRIPPING.nickLimit;
    verdict = {
      grade: nicked ? 'nicked' : 'bright',
      quality: share('good'),
      yieldMult: Math.max(0, 1 - share('shallow') * STRIPPING.shallowLoss),
    };
    setTimeout(() => finish(verdict), 1400); // a moment to see the result
  }

  function finish(result) {
    if (active !== game) return; // already closed
    active = null;
    cancelAnimationFrame(raf);
    for (const [t, f] of events) window.removeEventListener(t, f, true);
    root.remove();
    // After playing, take the mouse back so you can look around again. After Esc the
    // pause screen shows ("click to play"); the browser wouldn't allow grabbing it right then.
    if (result) {
      try { document.body.requestPointerLock?.()?.catch?.(() => {}); } catch { /* click to play instead */ }
    }
    resolve(result);
  }

  function draw() {
    ctx.clearRect(0, 0, W, H);
    const T = cfg.thickness, top = CY - T / 2;
    const t = Math.min(1, (knifeX - X0) / (X1 - X0));

    // The cable: black insulation, cut slices show copper (or damage).
    const sw = (X1 - X0) / n;
    for (let i = 0; i < n; i++) {
      const x = X0 + i * sw, s = slices[i];
      ctx.fillStyle = C.dark;
      ctx.fillRect(x, top, sw + 0.5, T);
      if (s === 'good' || s === 'deep') {
        ctx.fillStyle = C.copper;
        ctx.fillRect(x, CY - T * 0.22, sw + 0.5, T * 0.44);
        if (s === 'deep') { ctx.fillStyle = C.rust; ctx.fillRect(x, CY - T * 0.22, sw + 0.5, T * 0.12); }
      } else if (s === 'shallow') {
        ctx.fillStyle = C.panel; // insulation still stuck on
        ctx.fillRect(x, top, sw + 0.5, T);
        ctx.fillStyle = C.grey;
        ctx.fillRect(x + sw * 0.3, top + 2, sw * 0.4, 2);
      }
    }
    ctx.strokeStyle = C.panel; ctx.lineWidth = 2;
    ctx.strokeRect(X0, top, X1 - X0, T);

    // The wavy band where the knife tip should be.
    ctx.strokeStyle = C.warm; ctx.lineWidth = 1.5; ctx.setLineDash([5, 4]);
    for (const sign of [-1, 1]) {
      ctx.beginPath();
      for (let k = 0; k <= 60; k++) {
        const u = k / 60;
        const y = top + (centre(u) + sign * cfg.sweetWidth / 2) * T;
        if (k === 0) ctx.moveTo(X0 + u * (X1 - X0), y); else ctx.lineTo(X0 + u * (X1 - X0), y);
      }
      ctx.stroke();
    }
    ctx.setLineDash([]);

    // The knife: blade tip at the current depth, handle sticking up.
    const tipY = top + depth * T;
    ctx.fillStyle = C.grey;
    ctx.beginPath(); ctx.moveTo(knifeX, tipY); ctx.lineTo(knifeX - 5, tipY - 22); ctx.lineTo(knifeX + 11, tipY - 22); ctx.closePath(); ctx.fill();
    ctx.fillStyle = C.rust;
    ctx.fillRect(knifeX - 5, tipY - 52, 16, 30);

    // Depth gauge on the right: too deep (bottom) / good / too shallow (top).
    const gx = 585, gw = 26, c = centre(t), half = cfg.sweetWidth / 2;
    const gy = (d) => Y_MIN + d * (Y_MAX - Y_MIN);
    ctx.fillStyle = C.panel; ctx.fillRect(gx, Y_MIN, gw, Y_MAX - Y_MIN);
    ctx.fillStyle = C.good; ctx.fillRect(gx, gy(c - half), gw, gy(c + half) - gy(c - half));
    ctx.fillStyle = C.warm; ctx.fillRect(gx - 6, gy(depth) - 2, gw + 12, 4);
    ctx.fillStyle = C.grey; ctx.font = '11px monospace'; ctx.textAlign = 'center';
    ctx.fillText('PŁYTKO', gx + gw / 2, Y_MIN - 6);
    ctx.fillText('GŁĘBOKO', gx + gw / 2, Y_MAX + 14);

    // Live word: how the cut looks right now.
    const zone = zoneAt(depth, t);
    const label = ended ? (verdict.grade === 'bright' ? 'CZYSTA MIEDŹ!' : 'MIEDŹ NADCIĘTA')
      : zone === 'good' ? 'DOBRZE' : zone === 'deep' ? 'ZA GŁĘBOKO' : 'ZA PŁYTKO';
    ctx.font = 'bold 18px monospace'; ctx.textAlign = 'left';
    ctx.fillStyle = ended ? (verdict.grade === 'bright' ? C.good : C.rust)
      : zone === 'good' ? C.good : zone === 'deep' ? C.rust : C.grey;
    if (!held && !ended) { ctx.fillStyle = C.text; ctx.fillText('Przytrzymaj lewy przycisk myszy', X0, 60); }
    else ctx.fillText(label, X0, 60);
  }

  const game = { finish };
  raf = requestAnimationFrame(tick);
  return game;
}

function buildDom() {
  const root = document.createElement('div');
  root.style.cssText = 'position:fixed;inset:0;z-index:30;display:flex;align-items:center;justify-content:center;' +
    'background:rgba(20,22,15,.82);font:14px monospace;color:#e8dfc8;user-select:none;cursor:crosshair;';
  root.innerHTML = `
    <div style="width:min(660px,96vw);background:#2b2d27;border:2px solid #8f8d84;border-radius:6px;padding:14px 16px;box-shadow:0 0 30px #000">
      <div style="font:bold 18px monospace;letter-spacing:2px;color:#c87533">ZDEJMIJ IZOLACJĘ</div>
      <canvas width="${W}" height="${H}" style="display:block;width:100%;height:auto;background:#14160f;margin:8px 0;border:1px solid #8f8d84"></canvas>
      <div style="opacity:.85">Przytrzymaj lewy przycisk i przeciągaj nóż wzdłuż kabla.<br>
        Wysokość myszy = głębokość cięcia. Trzymaj czubek noża w pasie.</div>
      <div style="opacity:.65;margin-top:6px">Esc – anuluj (nic się nie zużyje)</div>
    </div>`;
  return root;
}
