// Steel scrap heaps as loot (#338). The goods yard has a fixed list of heap spots (src/data/scrapHeaps.js);
// each raid a few are "full": 1-3 pieces (rods, rims, radiators, beams) lie on top of the heap. Look at a full
// heap and hold F: a bar fills (time depends on the piece and the best tool you own, src/data/scrap.js),
// then the piece goes into the bag. Empty heaps stay as decoration.
import * as THREE from 'three';
import { ITEMS } from '../data/items.js';
import { SCRAP_IDS, EXTRACT_SECONDS, EXTRACT_NOISE, EXTRACT_SOUND } from '../data/scrap.js';
import { SCRAP_HEAPS as H } from '../data/scrapHeaps.js';
import { TOOLS } from '../data/tools.js';
import { CONTROLS } from '../data/controls.js';
import { createScrapHeap } from './depotJunk.js';
import { hasTool } from './tools.js';
import { reportPickup, reportExtract } from './stealth.js';
import { playUI } from '../audio/audio.js';
import { raidBuffer } from './sounds/raidSounds.js';
import { playPickup, playBagFull } from './sounds/actionSounds.js';

const rust = new THREE.MeshLambertMaterial({ color: 0x5a3a26, flatShading: true });
const steel = new THREE.MeshLambertMaterial({ color: 0x2b2d27, flatShading: true });
const box = (w, h, d, m) => new THREE.Mesh(new THREE.BoxGeometry(w, h, d), m);

// The piece as it sticks out of the heap: a hint that this heap is worth a look.
function pieceMesh(id) {
  const g = new THREE.Group();
  if (id === 'scrap_rod') {
    g.add(new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.05, 1.3, 7), rust));
    g.rotation.set(0.5, 0, 0.35);
  } else if (id === 'scrap_rim') {
    g.add(new THREE.Mesh(new THREE.TorusGeometry(0.42, 0.06, 5, 12), rust));
    g.rotation.set(1.0, 0.4, 0);
  } else if (id === 'scrap_radiator') {
    for (let k = 0; k < 8; k++) { const f = box(0.07, 0.6, 0.2, steel); f.position.x = (k - 3.5) * 0.09; g.add(f); }
    g.rotation.set(0.3, 0.5, 0.15);
  } else { // beam: an I-profile, longer than the rest
    const L = 1.7;
    const f2 = box(0.26, 0.04, L, rust);
    f2.position.y = 0.13;
    g.add(box(0.26, 0.04, L, rust), box(0.03, 0.26, L, rust), f2);
    g.rotation.set(0.35, 0.8, 0.2);
  }
  return g;
}

// Pieces in a full heap sit round its top, each at its own angle.
const topAt = (i, n, rad) => {
  const a = (i / n) * Math.PI * 2 + 0.5;
  return [Math.cos(a) * rad * 0.22, 0.5, Math.sin(a) * rad * 0.22];
};

const pick = (weights) => {
  const entries = SCRAP_IDS.map((id) => [id, weights[id] ?? 1]);
  let t = Math.random() * entries.reduce((s, e) => s + e[1], 0);
  for (const [id, w] of entries) { t -= w; if (t <= 0) return id; }
  return entries[0][0];
};

/** The heap models in a depot. groundAt(x, z) gives the floor height. Returns { group, colliders, heaps, reroll }. */
export function createScrapHeaps({ scene, groundAt = () => 0 }) {
  const group = new THREE.Group();
  group.name = 'scrapHeaps';
  scene.add(group);
  const colliders = [];
  const heaps = H.spots.map(([x, z, turn], i) => {
    const model = createScrapHeap(4000 + i, H.rad);
    const y = groundAt(x, z);
    model.position.set(x, y, z);
    model.rotation.y = turn;
    group.add(model);
    model.updateMatrixWorld(true);
    const b = new THREE.Box3().setFromObject(model).expandByScalar(-0.25);   // same as depotJunk.js: the outer pieces are thin
    b.min.y = y;
    colliders.push(b);
    // An invisible, forgiving target: the heap itself is low and lumpy, hard to aim at from a metre away.
    const aim = new THREE.Mesh(new THREE.CylinderGeometry(H.rad * 0.75, H.rad * 0.75, 0.9, 8), new THREE.MeshBasicMaterial({ visible: false, depthWrite: false }));
    aim.position.y = 0.45;
    model.add(aim);
    const marks = new THREE.Group();   // the pieces on top; rebuilt each raid
    model.add(marks);
    model.userData.scrapHeap = { pieces: [], marks, index: i };
    model.updateMatrixWorld(true);
    return model;
  });

  /** New raid: pick fullMin..fullMax heaps at random and fill each with pieces. */
  function reroll() {
    const n = Math.min(heaps.length, H.fullMin + Math.floor(Math.random() * (H.fullMax - H.fullMin + 1)));
    const full = new Set([...heaps].sort(() => Math.random() - 0.5).slice(0, n));
    for (const h of heaps) {
      const d = h.userData.scrapHeap;
      d.pieces.length = 0;
      d.marks.clear();
      if (!full.has(h)) continue;
      const count = H.piecesMin + Math.floor(Math.random() * (H.piecesMax - H.piecesMin + 1));
      for (let k = 0; k < count; k++) d.pieces.push(pick(H.weights));
      d.pieces.forEach((id, k) => {
        const m = pieceMesh(id);
        m.position.set(...topAt(k, count, H.rad));
        m.userData.pieceIndex = k;
        d.marks.add(m);
      });
      h.updateMatrixWorld(true);   // some places freeze matrix updates for speed: the heap is static, so do it by hand
    }
  }

  return { group, colliders, heaps, reroll };
}

// The best owned tool for a piece: the fastest one that can do it (bare hands count). Tools you don't own are
// skipped, so crowbar / wrench work as soon as they exist in tools.js (#340).
export function bestTool(itemId) {
  let best = null;
  for (const [tool, seconds] of Object.entries(EXTRACT_SECONDS[itemId] ?? {})) {
    if (seconds === null || (tool !== 'hands' && !hasTool(tool))) continue;
    if (!best || seconds < best.seconds) best = { tool, seconds };
  }
  return best;   // null = nothing you own can move it
}

const label = (css) => {
  const el = document.createElement('div');
  el.style.cssText = `position: fixed; left: 0; right: 0; ${css} text-align: center; display: none;
    color: #ece6d4; font-family: monospace; text-shadow: 0 0 6px #000; pointer-events: none;`;
  document.body.appendChild(el);
  return el;
};

/** Look at a full heap and hold F. Same prompt, toast and bar spots as pickup.js. */
export function createScrapSystem({ camera, scene, heapSet, bag, isActive }) {
  const ray = new THREE.Raycaster();
  ray.far = H.range;
  const center = new THREE.Vector2(0, 0);
  const prompt = label('top: calc(50% + 28px); font-weight: bold; font-size: 14px;');
  const toast = label('top: 18%; font-size: 15px; color: #e8c98a;');
  const bar = document.createElement('div');
  bar.style.cssText = 'position: fixed; left: 50%; top: calc(50% + 56px); width: 160px; height: 8px; margin-left: -80px; display: none;' +
    'background: #2b2d27; border: 1px solid #e8dfc8; pointer-events: none;';
  const fill = document.createElement('div');
  fill.style.cssText = 'height: 100%; width: 0; background: #c87533;';
  bar.appendChild(fill);
  document.body.appendChild(bar);
  let toastTimer = null;
  let target = null;     // the full heap under the crosshair
  let working = null;    // { heap, id, tool, t0, seconds, nextClang }
  let held = false;

  const showToast = (text, color = '#e8c98a', ms = 1800) => {
    toast.style.color = color; toast.textContent = text; toast.style.display = 'block';
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => (toast.style.display = 'none'), ms);
  };
  const stop = () => { working = null; bar.style.display = 'none'; };
  // One clang: the HAŁAS bar and the listeners (reportExtract, loudness per tool in data/scrap.js EXTRACT_NOISE) and the sound you hear.
  const noise = (tool) => {
    reportExtract(EXTRACT_NOISE[tool] ?? EXTRACT_NOISE.hands);
    const S = EXTRACT_SOUND[tool] ?? EXTRACT_SOUND.hands;
    playUI(raidBuffer(S.buffer), { volume: S.volume, rate: S.rate, scene });
  };

  // The first piece you can move with what you carry (a beam behind a rod waits); null = only tool-pieces left.
  function nextPiece(heap) {
    for (const id of heap.userData.scrapHeap.pieces) { const b = bestTool(id); if (b) return { id, ...b }; }
    return null;
  }

  function findTarget() {
    ray.setFromCamera(center, camera);
    const hit = ray.intersectObjects(heapSet.heaps, true).find((h) => !h.object.isSprite);
    let o = hit?.object;
    while (o && !o.userData.scrapHeap) o = o.parent;
    return o && o.userData.scrapHeap.pieces.length ? o : null;
  }

  function showPrompt() {
    const next = nextPiece(target);
    if (!next) {
      const need = target.userData.scrapHeap.pieces.map((id) => ITEMS[id].name.toLowerCase()).join(', ');
      prompt.textContent = `Kupa złomu (${need}): potrzebujesz narzędzia`;
    } else {
      const it = ITEMS[next.id];
      prompt.textContent = bag.fits(next.id)
        ? `[${CONTROLS.use.label}] Przytrzymaj: ${TOOLS[next.tool]?.scrapVerb ?? 'Wyciągnij gołymi rękami'} · ${it.name} · ${it.weightKg} kg (${next.seconds} s)`
        : `${it.name} · ${it.weightKg} kg: nie zmieści się do plecaka`;
    }
    prompt.style.display = 'block';
  }

  function begin() {
    if (!target || !isActive()) return;
    const next = nextPiece(target);
    if (!next) { showToast('Potrzebujesz narzędzia', '#ff8a6a', 2500); return; }
    if (!bag.fits(next.id)) {
      playBagFull(scene);
      showToast(`Plecak pełny! ${ITEMS[next.id].name} waży ${ITEMS[next.id].weightKg} kg`, '#ff8a6a');
      return;
    }
    working = { heap: target, id: next.id, tool: next.tool, t0: performance.now(), seconds: next.seconds, nextClang: 0 };
  }

  function finish() {
    const { heap, id, tool } = working;
    stop();
    const placed = bag.add(id); // true = bag, 'cart' = scrap cart (#347)
    if (!placed) { playBagFull(scene); showToast('Plecak pełny!', '#ff8a6a'); return; }
    const d = heap.userData.scrapHeap;
    const k = d.pieces.indexOf(id);
    d.pieces.splice(k, 1);
    d.marks.children.find((m) => m.userData.pieceIndex === k)?.removeFromParent();   // the piece no longer sticks out
    d.marks.children.forEach((m) => { if (m.userData.pieceIndex > k) m.userData.pieceIndex -= 1; });
    playPickup(scene, ITEMS[id].weightKg);
    reportPickup(ITEMS[id].weightKg);
    noise(tool);
    showToast(`+ ${ITEMS[id].name} · ${ITEMS[id].weightKg} kg${placed === 'cart' ? ' (na wózek)' : ''}`);
    target = null;
    prompt.style.display = 'none';
  }

  window.addEventListener('keydown', (e) => {
    if (e.code !== CONTROLS.use.code || e.repeat) return;
    held = true;
    if (!working) begin();
  });
  window.addEventListener('keyup', (e) => { if (e.code === CONTROLS.use.code) { held = false; stop(); } });
  window.addEventListener('blur', () => { held = false; stop(); });

  return {
    update() {
      const next = isActive() ? findTarget() : null;
      if (working) {
        if (next !== working.heap || !held || !isActive()) stop();   // look away or let go = cancelled
        else {
          const t = performance.now();
          const k = (t - working.t0) / (working.seconds * 1000);
          if (k >= 1) { finish(); return; }
          bar.style.display = 'block';
          fill.style.width = `${Math.round(k * 100)}%`;
          if (t >= working.nextClang) { working.nextClang = t + H.noiseEvery * 1000; noise(working.tool); }
        }
      }
      if (next !== target) {
        target = next;
        if (!target) prompt.style.display = 'none';
      }
      if (target && !working) showPrompt();   // every frame: your tools and bag may have changed
    },
    reset() { stop(); target = null; held = false; prompt.style.display = 'none'; toast.style.display = 'none'; },
  };
}
