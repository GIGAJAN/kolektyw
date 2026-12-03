// Sneaking: how loud and how visible you are right now. The walking controls
// report how you move; the raid measures the light where you stand; guards,
// soldiers and residents read these two numbers. The light gem at the bottom
// of the screen shows your visibility (a dim stone in the dark, bright in light).
import * as THREE from 'three';
import { NOISE, LIGHT, SURFACES, SLOW_WALK } from '../data/stealth.js';

let noise = 0;          // 0..1, see data/stealth.js
let visibility = 1;     // 0..1
let crouching = false;
let lying = false;     // V: prone (#147)
let covered = false;   // something solid right over your head (a wagon, a table)
let skyline = false;   // up on a wagon roof: an outline against the sky
let hidingIn = false;  // inside a wardrobe / locker / wagon (#152)
let landTimer = 0;
let bodyPoints = null; // [head, chest, knees] in the world, from playerBody.js
let surfaceFn = () => 'concrete'; // (x, z) -> floor id, set by the raid place you're in

// Which floor is under you (data/stealth.js SURFACES).
export function setSurfaceMap(fn) { surfaceFn = fn ?? (() => 'concrete'); }
export const surfaceAt = (x, z) => (SURFACES[surfaceFn(x, z)] ? surfaceFn(x, z) : 'concrete');

// The sky's say (src/world/sky.js): rain covers your noise, a bright moon or the day lights you a little.
let skyNoise = 1, skyLight = 0;
export function setSkyEffect({ noise: n = 1, light = 0 } = {}) { skyNoise = n; skyLight = light; }

export const currentNoise = () => noise * skyNoise;
export const currentVisibility = () => visibility;
export const isCrouching = () => crouching;
export const isProne = () => lying;
// 0..1: how well hidden you are regardless of light. Lying under a wagon is the best spot in the game.
export const currentHidden = () => (hidingIn ? 1 : lying ? (covered ? 1 : 0.45) : 0);
export const isHiding = () => hidingIn;
// Where your head, chest and knees are: a guard checks each, so he sees what sticks out from cover.
export const currentBodyPoints = () => bodyPoints;
export function setBodyPoints(points) { bodyPoints = points; }

// From playerControls.js, every frame.
// panting: 0..1 how hard you're breathing after a sprint; load: 0..1 how full your bag is.
export function reportMovement({ moving, running, crouch, prone = false, under = false, ladder = false, vault = false, hiding = false, high = false, slow = false, dt, panting = 0, load = 0, x = 0, z = 0 }) {
  crouching = crouch || prone;
  lying = prone;
  covered = under;
  skyline = high;
  hidingIn = hiding;
  landTimer = Math.max(0, landTimer - dt);
  let step = !moving ? NOISE.still : vault ? NOISE.vault : ladder ? NOISE.ladder : prone ? NOISE.prone : crouch ? NOISE.crouch : running ? NOISE.run : slow ? SLOW_WALK.noise : NOISE.walk;
  if (step > 0 && !ladder && !vault) step = Math.min(1, step * (1 + NOISE.load * load) * SURFACES[surfaceAt(x, z)].noise); // a heavy bag clanks; glass is loud, sand quiet
  noise = Math.max(step, landTimer > 0 ? NOISE.land : 0, NOISE.panting * panting);
}

// A heavy landing after a jump: loud for a moment, and anyone listening hears a thump.
// height: how far you fell (m). A small hop is softer than a jump off a crate.
export function reportLanding(height = 1) {
  landTimer = NOISE.landFor;
  window.dispatchEvent(new CustomEvent('raid:noise', { detail: { kind: 'land', height } }));
}

// ---- light ----------------------------------------------------------------

const _p = new THREE.Vector3();
const _d = new THREE.Vector3();
const _dir = new THREE.Vector3();

// How lit is the spot at `pos` in `scene`? Lamps and beams near you add light;
// your own flashlight (`own`) doesn't light you up, it gives you away (flashlightOn).
export function measureLight(scene, pos, { own, flashlightOn, givesAway = 1, moving }) {
  let light = LIGHT.base + skyLight;
  scene.traverse((o) => {
    if (!o.isLight || o === own || !o.visible || o.intensity <= 0) return;
    if (o.isDirectionalLight) { light += LIGHT.moon * o.intensity; return; }
    if (!o.isPointLight && !o.isSpotLight) return;
    o.getWorldPosition(_p);
    const d2 = _p.distanceToSquared(pos);
    if (o.distance && d2 > o.distance * o.distance) return;
    if (o.isSpotLight) { // only inside the beam
      o.target.getWorldPosition(_dir).sub(_p).normalize();
      _d.subVectors(pos, _p).normalize();
      if (_d.dot(_dir) < Math.cos(o.angle)) return;
    }
    light += LIGHT.perLamp * o.intensity / (1 + d2);
  });
  if (flashlightOn) light += LIGHT.flashlight * givesAway; // a red filter gives you away less, a cold bulb more
  if (lying) light *= LIGHT.prone;
  else if (crouching) light *= LIGHT.crouch;
  if (covered) light *= LIGHT.covered;
  if (hidingIn) light *= LIGHT.hiding;
  if (skyline && !covered) light *= LIGHT.skyline; // (only reported outdoors, see playerControls setOutdoors)
  if (!moving) light *= LIGHT.still;
  visibility = Math.max(0, Math.min(1, light));
  return visibility;
}

// ---- the light gem --------------------------------------------------------

export function createLightGem() {
  const el = document.createElement('div');
  el.style.cssText = `position:fixed;left:50%;bottom:18px;transform:translateX(-50%);z-index:10;display:none;pointer-events:none;
    text-align:center;font:bold 11px monospace;color:#e8dfc8;text-shadow:0 0 6px #000;letter-spacing:1px`;
  el.innerHTML = `<div data-gem style="width:26px;height:26px;margin:0 auto 4px;transform:rotate(45deg);
    border:2px solid #5a4632;box-shadow:0 0 6px #000"></div><div data-label></div>`;
  document.body.appendChild(el);
  const gem = el.querySelector('[data-gem]'), label = el.querySelector('[data-label]');
  return {
    show(v) { el.style.display = v ? 'block' : 'none'; },
    update() {
      // From dark concrete to flashlight-cream, with a glow when you're lit up.
      const v = visibility;
      const mix = (a, b) => Math.round(a + (b - a) * v);
      gem.style.background = `rgb(${mix(0x2b, 0xff)},${mix(0x2d, 0xe3)},${mix(0x27, 0xa8)})`;
      gem.style.boxShadow = `0 0 ${4 + v * 14}px rgba(255,227,168,${(v * 0.8).toFixed(2)})`;
      label.textContent = hidingIn ? 'W KRYJÓWCE' : lying ? (covered ? 'LEŻYSZ · W CIENIU' : 'LEŻYSZ') : crouching ? 'KUCASZ' : '';
    },
  };
}
