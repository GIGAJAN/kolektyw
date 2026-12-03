// Chemical lab minigame (#35): a recipe puzzle on a 2D screen over the 3D game.
// A board's precious metals are dissolved one at a time. For each you pick
//   the metal to recover, a BATH (A / B / C), a TEMPERATURE and a TIME.
// Every metal has a secret recipe (src/data/minigames.js, CHEM_LAB.recipes):
//   all three right  -> the whole metal comes out (times the lab level's yieldMult)
//   bath + one right -> a weak yield, and the log tells you which way the other one was off
//   anything else    -> that metal is lost and FUMES escape: Heat (if state.heat exists), less with a better lab
// What you work out is written into the recipe notebook on the right (state.chemNotes, saved).
//
//   openChemLabMinigame({ items }) -> Promise<{ itemId, yields, runs, heat } | null>
//   items: electronics ids to choose from (see labTargets). yields: metal id -> kg for addMetal().
//   heat: fumes to add with addHeat(). null = nothing was run (Esc first): nothing is used up.
import { CHEM_LAB as L } from '../data/minigames.js';
import { ITEMS } from '../data/items.js';
import { METALS } from '../data/metals.js';
import { state } from '../state.js';
import { autosave } from '../ui/savedFlash.js';
import { effectsOf } from '../cellar/upgrades.js';
import { chemSfx } from './chemLabSounds.js';
import { openPanel, closePanel } from '../ui/uiLock.js';

const METAL_ORDER = ['gold', 'palladium', 'silver'];
// Moodboard colours: dark panel, cream text, copper, "good" green, rust for mistakes, brass for titles.
const C = { panel: '#2b2d27', edge: '#8f8d84', text: '#e8dfc8', brass: '#e0b25a', good: '#9fdc7a', rust: '#8a4a35',
  warn: '#ff8a6a', dark: '#14160f', warm: '#ffe3a8', copper: '#c87533', moss: '#8a9174' };

let active = null; // only one minigame at a time

// How much of each lab metal (kg) a board holds: { gold: 0.0012, silver: 0.015 } (empty = nothing for the lab).
export function labTargets(itemId) {
  const grams = ITEMS[itemId]?.yields?.grams ?? {};
  const out = {};
  for (const m of METAL_ORDER) if (grams[m] > 0) out[m] = grams[m] / 1000;
  return out;
}

export function openChemLabMinigame({ items }) {
  const ids = (items ?? []).filter((id) => Object.keys(labTargets(id)).length > 0);
  if (active || ids.length === 0) return Promise.resolve(null);
  return new Promise((resolve) => { active = createGame(ids, resolve); });
}

// Closes the minigame from outside (the player left the cellar). Keeps what was already dissolved.
export function cancelChemLabMinigame() {
  active?.finish();
}

// The recipe's tolerances as the current lab level sees them.
const tolOf = (rec, fx) => ({ temp: rec.tempTol * fx.tolMult, time: rec.timeTol * fx.tolMult });

// What one bath gives. Pure: easy to reason about (and to test by hand).
// -> { bathOk, tempDir, timeDir, share } where dir is 0 (right), -1 (too low / short) or 1 (too high / long)
export function judgeBath(metal, { bath, temp, time }, fx) {
  const rec = L.recipes[metal];
  const tol = tolOf(rec, fx);
  const bathOk = bath === rec.bath;
  const tempDir = Math.abs(temp - rec.temp) <= tol.temp ? 0 : Math.sign(temp - rec.temp);
  const timeDir = Math.abs(time - rec.time) <= tol.time ? 0 : Math.sign(time - rec.time);
  const right = (bathOk ? 1 : 0) + (tempDir === 0 ? 1 : 0) + (timeDir === 0 ? 1 : 0);
  const share = right === 3 ? 1 : bathOk && right === 2 ? L.weakShare : 0;
  return { bathOk, tempDir, timeDir, share };
}

const learn = (metal, part) => {
  const known = (state.chemNotes[metal] ??= []);
  if (known.includes(part)) return false;
  known.push(part);
  return true;
};

function createGame(itemIds, resolve) {
  let itemId = itemIds[0];
  let remaining = { ...labTargets(itemId) };
  let target = Object.keys(remaining)[0];
  let bath = L.baths[0].id;
  let temp = 60, time = 4;
  const got = {};
  let runs = 0, heat = 0, running = null, ended = false;
  const log = [];

  const root = document.createElement('div');
  root.style.cssText = 'position:fixed;inset:0;z-index:30;display:flex;align-items:center;justify-content:center;' +
    `background:rgba(8,7,5,.72);font:14px monospace;color:${C.text};`;
  root.innerHTML = `
    <div style="width:min(760px,96vw);max-height:94vh;overflow:auto;background:${C.panel};border:2px solid ${C.edge};border-radius:6px;padding:16px 18px;box-shadow:0 0 30px #000">
      <div style="display:flex;justify-content:space-between;align-items:baseline">
        <div style="font:bold 20px monospace;letter-spacing:2px;color:${C.brass}">LABORATORIUM</div>
        <div data-fx style="font-size:12px;opacity:.75"></div>
      </div>
      <div style="display:flex;gap:16px;flex-wrap:wrap;margin-top:10px">
        <div style="flex:1 1 340px;min-width:300px">
          <div data-items style="margin-bottom:8px"></div>
          <div style="opacity:.7;margin-bottom:4px">1. Który metal odzyskać?</div>
          <div data-targets style="display:flex;gap:6px;margin-bottom:10px"></div>
          <div style="opacity:.7;margin-bottom:4px">2. Kąpiel</div>
          <div data-baths style="display:flex;gap:6px;margin-bottom:10px"></div>
          <div style="opacity:.7">3. Temperatura: <b data-tempv style="color:${C.warm}"></b></div>
          <input data-temp type="range" style="width:100%">
          <div style="opacity:.7;margin-top:6px">4. Czas: <b data-timev style="color:${C.warm}"></b></div>
          <input data-time type="range" style="width:100%">
          <div style="display:flex;gap:8px;margin-top:12px;align-items:center">
            <canvas data-cv width="150" height="110" style="background:${C.dark};border:1px solid ${C.edge}"></canvas>
            <div style="flex:1">
              <div data-start></div>
              <div data-msg style="min-height:34px;margin-top:6px;font-weight:bold"></div>
            </div>
          </div>
        </div>
        <div style="flex:1 1 240px;min-width:220px">
          <div style="font:bold 14px monospace;color:${C.brass};margin-bottom:4px">ZESZYT RECEPTUR</div>
          <div data-book style="background:#e8dfc8;color:#26221b;padding:8px 10px;border-radius:3px;line-height:1.5"></div>
          <div style="opacity:.7;margin:10px 0 4px">Dziennik prób</div>
          <div data-log style="font-size:12px;min-height:60px;max-height:130px;overflow:auto"></div>
        </div>
      </div>
      <div style="display:flex;justify-content:space-between;align-items:center;margin-top:12px">
        <div data-got style="color:${C.good}"></div>
        <div data-end></div>
      </div>
    </div>`;
  const q = (s) => root.querySelector(s);
  const btn = (label, bg = C.brass, fg = '#1d1a14') => {
    const b = document.createElement('button');
    b.textContent = label;
    b.style.cssText = `padding:6px 12px;cursor:pointer;color:${fg};background:${bg};border:1px solid #8a6a2a;border-radius:3px;font:bold 13px monospace;`;
    return b;
  };
  const tempEl = q('[data-temp]'), timeEl = q('[data-time]');
  Object.assign(tempEl, { min: L.temp.min, max: L.temp.max, step: L.temp.step, value: temp });
  Object.assign(timeEl, { min: L.time.min, max: L.time.max, step: L.time.step, value: time });
  const startBtn = btn('Zanurz (start)');
  const endBtn = btn('Skończ i zabierz metal', '#8a8170');
  q('[data-start]').appendChild(startBtn);
  q('[data-end]').appendChild(endBtn);
  document.body.appendChild(root);
  openPanel('chemLab'); // the minigame takes the mouse

  const fx = () => effectsOf('chemLab');
  const unit = (m, kg) => `${(kg * 1000).toFixed(1)} g ${METALS[m].name}`;
  const say = (text, color = C.text) => { const el = q('[data-msg]'); el.textContent = text; el.style.color = color; };

  function renderChoices() {
    // Boards: pick before the first bath only.
    const itemsEl = q('[data-items]');
    itemsEl.innerHTML = '';
    for (const id of itemIds) {
      const b = btn(ITEMS[id].name, id === itemId ? C.brass : '#5a5040', id === itemId ? '#1d1a14' : C.text);
      b.style.marginRight = '6px';
      b.style.marginBottom = '4px';
      b.disabled = runs > 0 || !!running;
      b.style.opacity = b.disabled && id !== itemId ? 0.4 : 1;
      b.addEventListener('click', () => {
        itemId = id;
        remaining = { ...labTargets(id) };
        target = Object.keys(remaining)[0];
        renderChoices();
      });
      itemsEl.appendChild(b);
    }
    const tEl = q('[data-targets]');
    tEl.innerHTML = '';
    for (const m of METAL_ORDER) {
      const left = remaining[m];
      const b = btn(left ? `${METALS[m].name} ${(left * 1000).toFixed(1)} g` : `${METALS[m].name} -`, m === target ? C.brass : '#5a5040', m === target ? '#1d1a14' : C.text);
      b.disabled = !left || !!running;
      b.style.opacity = left ? 1 : 0.4;
      b.addEventListener('click', () => { target = m; renderChoices(); });
      tEl.appendChild(b);
    }
    const bEl = q('[data-baths]');
    bEl.innerHTML = '';
    for (const b of L.baths) {
      const el = btn(b.name, b.color, C.dark);
      el.style.outline = b.id === bath ? `3px solid ${C.text}` : 'none';
      el.disabled = !!running;
      el.addEventListener('click', () => { bath = b.id; renderChoices(); });
      bEl.appendChild(el);
    }
    q('[data-tempv]').textContent = `${temp} °C`;
    q('[data-timev]').textContent = `${time} min`;
    tempEl.disabled = timeEl.disabled = startBtn.disabled = !!running || !target;
    const lvl = state.upgrades.chemLab ?? 1;
    q('[data-fx]').textContent = `poz. ${lvl} · wydajność ${Math.round(fx().yieldMult * 100)}% · opary x${fx().fumeMult}`;
    renderBook();
    renderGot();
  }

  // The notebook: what you know about each metal's recipe, "???" for the rest.
  function renderBook() {
    const rows = METAL_ORDER.filter((m) => Object.hasOwn(L.recipes, m)).map((m) => {
      const known = state.chemNotes[m] ?? [];
      const r = L.recipes[m];
      const part = (k, text) => (known.includes(k) ? `<b>${text}</b>` : '???');
      return `<div><b>${METALS[m].name}</b>: ${part('bath', 'kąpiel ' + r.bath)} · ${part('temp', `${r.temp} ±${r.tempTol} °C`)} · ${part('time', `${r.time} ±${r.timeTol} min`)}</div>`;
    });
    q('[data-book]').innerHTML = rows.join('') + '<div style="font-size:11px;opacity:.7;margin-top:6px">(tolerancje bez bonusu poziomu lab.)</div>';
  }

  function renderGot() {
    const parts = Object.entries(got).filter(([, kg]) => kg > 0).map(([m, kg]) => unit(m, kg));
    q('[data-got]').textContent = parts.length ? `Odzyskano: ${parts.join(', ')}` : '';
    q('[data-log]').innerHTML = log.map((l) => `<div style="color:${l.color}">${l.text}</div>`).join('') || '<div style="opacity:.6">Jeszcze nic nie próbowałeś.</div>';
  }

  tempEl.addEventListener('input', () => { temp = Number(tempEl.value); q('[data-tempv]').textContent = `${temp} °C`; });
  timeEl.addEventListener('input', () => { time = Number(timeEl.value); q('[data-timev]').textContent = `${time} min`; });

  // ----- one bath -----
  function startRun() {
    if (running || ended || !target) return;
    const metal = target, tryBath = { bath, temp, time };
    const j = judgeBath(metal, tryBath, fx());
    running = { t: 0, bath: L.baths.find((b) => b.id === bath), j, metal };
    chemSfx('bubble');
    say('Metal się rozpuszcza…');
    renderChoices();
  }
  startBtn.addEventListener('click', startRun);

  function finishRun() {
    const { j, metal, bath: b } = running;
    running = null;
    runs += 1;
    const kg = remaining[metal];
    delete remaining[metal];
    const hints = [];
    if (j.bathOk) {
      if (learn(metal, 'bath')) hints.push('Kąpiel dobra, zapisano w zeszycie.');
      if (j.tempDir === 0 && learn(metal, 'temp')) hints.push('Temperatura trafiona.');
      if (j.timeDir === 0 && learn(metal, 'time')) hints.push('Czas trafiony.');
      if (j.tempDir) hints.push(j.tempDir < 0 ? 'Za zimno.' : 'Za gorąco.');
      if (j.timeDir) hints.push(j.timeDir < 0 ? 'Za krótko.' : 'Za długo.');
      autosave();
    } else hints.push('To nie ta kąpiel: nic się nie dzieje jak trzeba.');
    const head = `${b.id} · ${temp} °C · ${time} min · ${METALS[metal].name}`;
    if (j.share > 0) {
      const gotKg = kg * j.share * fx().yieldMult;
      got[metal] = (got[metal] ?? 0) + gotKg;
      const full = j.share === 1;
      log.unshift({ color: full ? C.good : C.warm, text: `${head}: ${full ? 'czysty metal' : 'słaby uzysk'} (${unit(metal, gotKg)}). ${hints.join(' ')}` });
      say(full ? `Czysty ${METALS[metal].name.toLowerCase()}!` : 'Słaby uzysk: coś jeszcze nie gra.', full ? C.good : C.warm);
      chemSfx('clink');
    } else {
      const puff = L.fumeHeat * fx().fumeMult;
      heat += puff;
      log.unshift({ color: C.warn, text: `${head}: metal przepadł, opary! ${hints.join(' ')}` });
      say(puff < 2 ? 'Metal przepadł, ale wyciąg zrobił swoje: prawie bez oparów.' : 'Metal przepadł i uciekły opary! Sąsiedzi coś czują.', C.warn);
      chemSfx('fume', { volume: Math.min(0.8, 0.25 + puff / 20) });
    }
    if (Object.keys(remaining).length === 0) {
      target = null;
      say('Płyta wyczerpana.', C.text);
      setTimeout(finish, 1800);
    } else target = Object.keys(remaining)[0];
    renderChoices();
  }

  // ----- the little beaker -----
  const cv = q('[data-cv]');
  const ctx = cv.getContext('2d');
  const bubbles = Array.from({ length: 14 }, () => ({ x: Math.random(), y: Math.random(), s: 0.3 + Math.random() }));
  let last = performance.now(), raf = 0;

  function draw(dt) {
    ctx.clearRect(0, 0, 150, 110);
    const color = running ? running.bath.color : L.baths.find((b) => b.id === bath).color;
    const hot = temp / L.temp.max;
    // beaker
    ctx.strokeStyle = C.edge; ctx.lineWidth = 3;
    ctx.beginPath(); ctx.moveTo(35, 14); ctx.lineTo(35, 92); ctx.lineTo(115, 92); ctx.lineTo(115, 14); ctx.stroke();
    ctx.fillStyle = color; ctx.globalAlpha = 0.75;
    ctx.fillRect(37, 40, 76, 50); ctx.globalAlpha = 1;
    if (running) {
      for (const b of bubbles) {
        b.y -= dt * (0.25 + hot * 0.6) * b.s;
        if (b.y < 0) { b.y = 1; b.x = Math.random(); }
        ctx.fillStyle = C.text; ctx.globalAlpha = 0.5;
        ctx.beginPath(); ctx.arc(40 + b.x * 70, 40 + b.y * 48, 1.5 + b.s * 1.5, 0, 6.3); ctx.fill();
      }
      ctx.globalAlpha = 1;
      const bad = !running.j.bathOk || running.j.share === 0;
      if (bad && running.t > L.runSeconds * 0.5) { // rust-coloured fumes above the glass
        ctx.fillStyle = C.rust; ctx.globalAlpha = 0.4;
        for (let i = 0; i < 5; i++) { ctx.beginPath(); ctx.arc(55 + i * 10, 22 - ((running.t * 14 + i * 7) % 20), 6, 0, 6.3); ctx.fill(); }
        ctx.globalAlpha = 1;
      }
    }
    // thermometer: red column up to the temperature
    ctx.fillStyle = C.dark; ctx.fillRect(126, 10, 8, 82);
    ctx.fillStyle = hot > 0.8 ? C.warn : C.copper; ctx.fillRect(127, 92 - 80 * hot, 6, 80 * hot);
    // progress under the beaker
    if (running) { ctx.fillStyle = C.good; ctx.fillRect(35, 102, 80 * Math.min(1, running.t / L.runSeconds), 4); }
  }

  function tick(t) {
    const dt = Math.min(0.05, (t - last) / 1000);
    last = t;
    if (running) {
      running.t += dt;
      if (running.t >= L.runSeconds) finishRun();
    }
    draw(dt);
    if (!ended) raf = requestAnimationFrame(tick);
  }
  raf = requestAnimationFrame(tick);

  // ----- leaving -----
  // While open, keys don't reach the 3D game (Esc ends the session, keeping what is dissolved).
  const swallow = (e) => {
    if (e.code === 'Escape' && e.type === 'keydown') finish();
    e.stopImmediatePropagation();
  };
  window.addEventListener('keydown', swallow, true);
  window.addEventListener('keyup', swallow, true);
  endBtn.addEventListener('click', finish);

  function finish() {
    if (ended) return;
    ended = true;
    if (active !== game) return;
    active = null;
    cancelAnimationFrame(raf);
    window.removeEventListener('keydown', swallow, true);
    window.removeEventListener('keyup', swallow, true);
    root.remove();
    closePanel('chemLab'); // take the mouse back (or a small "click to play" hint)
    if (runs === 0) { resolve(null); return; }
    const yields = {};
    for (const [m, kg] of Object.entries(got)) if (kg > 0) yields[m] = Math.round(kg * 1e6) / 1e6;
    resolve({ itemId, yields, runs, heat });
  }

  const game = { finish };
  renderChoices();
  say('Wybierz metal, kąpiel, temperaturę i czas. Błąd kosztuje metal i daje opary.');
  return game;
}
