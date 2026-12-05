// Look at a cable and press E to put it in your bag (see bag.js).
// If it's too heavy for what's left in the bag, it stays where it is.
// F cuts the end to see what metal is inside (see inspect.js).
import * as THREE from 'three';
import { ITEMS } from '../data/items.js';
import { PLAYER } from '../data/player.js';
import { revealCore } from './cableModels.js';
import { labelFor, describeCore, verdict } from './inspect.js';
import { playPickup, playSnip, playBagFull, playZap, playGrind } from './sounds/actionSounds.js';
import { reportPickup } from './stealth.js';
import { hasTool, needsGrinder } from './tools.js';
import { CONTROLS } from '../data/controls.js';

const HIGHLIGHT = new THREE.Color(0x3a3524);
const NO_GLOW = new THREE.Color(0x000000);

// pickups: a Set of models made by createCableModel (each has userData.itemId).
// failRaid: called when you grab a live cable (shock).
export function createPickupSystem(camera, scene, pickups, bag, isActive, { failRaid } = {}) {
  const ray = new THREE.Raycaster();
  ray.far = PLAYER.pickupRange;
  const center = new THREE.Vector2(0, 0);
  // Same spot and look as the "[F] …" prompt from src/interact.js (cellar door).
  const prompt = createLabel('top: calc(50% + 28px); font-weight: bold; font-size: 14px;');
  const toast = createLabel('top: 18%; font-size: 15px; color: #e8c98a;');
  let toastTimer = null;
  let target = null;

  // R (CONTROLS.inspect): cut the end open and see the core.
  window.addEventListener('keydown', (e) => {
    if (e.code !== CONTROLS.inspect.code || e.repeat || !target || !isActive()) return;
    const id = target.userData.itemId;
    if (ITEMS[id].kind !== 'cable') return; // only cables can be cut open (valuables, electronics: no)
    if (isLive(target) && !hasTool('insulated_gloves')) { // never cut a live cable bare-handed
      showToast('Pod napięciem! Nie dotykaj. Odetnij prąd w skrzynce bezpieczników.', '#ff8a6a', 3500);
      return;
    }
    if (!target.userData.inspected) {
      playSnip(scene);
      // Cutting is a bit noisy: building dangers (residents) may listen. See hazards/.
      window.dispatchEvent(new CustomEvent('raid:noise', { detail: { kind: 'cut' } }));
    }
    revealCore(target);
    showPrompt();
    showToast(`${describeCore(id)}. ${verdict(id)}`, '#d8e6f0', 3500);
  });

  window.addEventListener('keydown', (e) => {
    if (e.code !== CONTROLS.use.code || e.repeat || !target || !isActive()) return;
    const id = target.userData.itemId;
    if (isLive(target) && !hasTool('insulated_gloves')) { // grabbed a live wire: shock, raid over
      playZap(scene);
      showToast('Prąd! Poraziło cię.', '#ff8a6a', 2500);
      failRaid?.('shock');
      return;
    }
    if (needsGrinder(id)) { // thick cable: only with the angle grinder, and it is loud
      if (!hasTool('angle_grinder')) {
        showToast('Za gruby na ręczne cięcie. Potrzebna szlifierka kątowa.', '#ff8a6a', 2500);
        return;
      }
      if (bag.fits(id)) { // no noise if it wouldn't fit anyway
        playGrind(scene);
        window.dispatchEvent(new CustomEvent('raid:noise', { detail: { kind: 'grinder' } }));
      }
    }
    const gloved = isLive(target); // only reachable with the insulated gloves
    if (!bag.add(id)) {
      playBagFull(scene);
      const spare = Math.round((PLAYER.bagCapacityKg - bag.weight()) * 10) / 10;
      showToast(`Plecak pełny! ${ITEMS[id].name} waży ${ITEMS[id].weightKg} kg, a zostało miejsca na ${spare} kg`, '#ff8a6a');
      return;
    }
    playPickup(scene, ITEMS[id].weightKg);
    // Friends in the same building lose this piece too (src/net/avatars.js).
    window.dispatchEvent(new CustomEvent('raid:took', { detail: { netId: target.userData.netId } }));
    reportPickup(ITEMS[id].weightKg); // a rustle or a clank by weight: HAŁAS bar, guards in earshot, the railway worker
    setGlow(target, NO_GLOW);
    target.removeFromParent();
    pickups.delete(target);
    target = null;
    prompt.style.display = 'none';
    showToast(`+ ${ITEMS[id].name} · ${ITEMS[id].weightKg} kg${gloved ? ' (rękawice wytrzymały prąd)' : ''}`);
  });

  function showToast(text, color = '#e8c98a', ms = 1800) {
    toast.style.color = color;
    toast.textContent = text;
    toast.style.display = 'block';
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => (toast.style.display = 'none'), ms);
  }

  // Name and weight as far as you can tell; "[R] Sprawdź" until you've cut it open.
  function showPrompt() {
    const { name, weight } = labelFor(target);
    if (isLive(target) && hasTool('voltage_tester') && !hasTool('insulated_gloves')) { // the tester shows it
      prompt.textContent = `${name}: POD NAPIĘCIEM, nie dotykaj! Odetnij prąd w skrzynce bezpieczników`;
      prompt.style.display = 'block';
      return;
    }
    const grinder = needsGrinder(target.userData.itemId) && !hasTool('angle_grinder') ? ' · potrzebna szlifierka kątowa' : '';
    if (isLive(target) && hasTool('voltage_tester')) { // tester + gloves: you know, and you can take it
      prompt.textContent = `[${CONTROLS.use.label}] Podnieś (POD NAPIĘCIEM, rękawice chronią): ${name} · ${weight}${grinder}`;
      prompt.style.display = 'block';
      return;
    }
    const check = target.userData.inspected || ITEMS[target.userData.itemId].kind !== 'cable' ? '' : `   [${CONTROLS.inspect.label}] Sprawdź rdzeń`;
    prompt.textContent = bag.fits(target.userData.itemId)
      ? `[${CONTROLS.use.label}] Podnieś: ${name} · ${weight}${grinder}${check}`
      : `${name} · ${weight}: nie zmieści się do plecaka${check}`;
    prompt.style.display = 'block';
  }

  function update() {
    const next = isActive() ? findTarget() : null;
    if (next === target) return;
    if (target) setGlow(target, NO_GLOW);
    target = next;
    if (target) {
      setGlow(target, HIGHLIGHT);
      showPrompt();
    } else {
      prompt.style.display = 'none';
    }
  }

  // The first thing under the crosshair counts, so walls block cables behind them.
  function findTarget() {
    ray.setFromCamera(center, camera);
    // See-through glows (like the green exit column and its sign) don't block your aim.
    const hit = ray.intersectObjects(scene.children, true)
      .find((h) => !h.object.isSprite && h.object.material?.depthWrite !== false);
    let obj = hit?.object;
    while (obj && !pickups.has(obj)) obj = obj.parent;
    return obj ?? null;
  }

  // Call when leaving the raid, so no glow or prompt stays behind.
  function reset() {
    if (target) setGlow(target, NO_GLOW);
    target = null;
    prompt.style.display = 'none';
  }

  return { update, reset };
}

// A live cable that the fuse box has not made safe yet.
const isLive = (model) => model.userData.live && !model.userData.safe;

function setGlow(model, color) {
  model.traverse((o) => o.material?.emissive?.copy(color));
}

function createLabel(position) {
  const el = document.createElement('div');
  el.style.cssText = `
    position: fixed; left: 0; right: 0; ${position} text-align: center; display: none;
    color: #ece6d4; font-family: monospace; text-shadow: 0 0 6px #000; pointer-events: none;`;
  document.body.appendChild(el);
  return el;
}
