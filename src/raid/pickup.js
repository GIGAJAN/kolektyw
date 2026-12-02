// Look at a cable and press E to put it in your bag (see bag.js).
// If it's too heavy for what's left in the bag, it stays where it is.
import * as THREE from 'three';
import { ITEMS } from '../data/items.js';
import { PLAYER } from '../data/player.js';

const HIGHLIGHT = new THREE.Color(0x3a3524);
const NO_GLOW = new THREE.Color(0x000000);

// pickups: a Set of models made by createCableModel (each has userData.itemId).
export function createPickupSystem(camera, scene, pickups, bag, isActive) {
  const ray = new THREE.Raycaster();
  ray.far = PLAYER.pickupRange;
  const center = new THREE.Vector2(0, 0);
  // Same spot and look as the "[E] …" prompt from src/interact.js (cellar door).
  const prompt = createLabel('top: calc(50% + 28px); font-weight: bold; font-size: 14px;');
  const toast = createLabel('top: 18%; font-size: 15px; color: #e8c98a;');
  let toastTimer = null;
  let target = null;

  window.addEventListener('keydown', (e) => {
    if (e.code !== 'KeyE' || e.repeat || !target || !isActive()) return;
    const id = target.userData.itemId;
    if (!bag.add(id)) {
      const spare = Math.round((PLAYER.bagCapacityKg - bag.weight()) * 10) / 10;
      showToast(`Plecak pełny! ${ITEMS[id].name} waży ${ITEMS[id].weightKg} kg, a zostało miejsca na ${spare} kg`, '#ff8a6a');
      return;
    }
    setGlow(target, NO_GLOW);
    target.removeFromParent();
    pickups.delete(target);
    target = null;
    prompt.style.display = 'none';
    showToast(`+ ${ITEMS[id].name} · ${ITEMS[id].weightKg} kg`);
  });

  function showToast(text, color = '#e8c98a') {
    toast.style.color = color;
    toast.textContent = text;
    toast.style.display = 'block';
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => (toast.style.display = 'none'), 1800);
  }

  function update() {
    const next = isActive() ? findTarget() : null;
    if (next === target) return;
    if (target) setGlow(target, NO_GLOW);
    target = next;
    if (target) {
      setGlow(target, HIGHLIGHT);
      const item = ITEMS[target.userData.itemId];
      prompt.textContent = bag.fits(target.userData.itemId)
        ? `[E] Podnieś: ${item.name} · ${item.weightKg} kg`
        : `${item.name} · ${item.weightKg} kg: nie zmieści się do plecaka`;
      prompt.style.display = 'block';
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
