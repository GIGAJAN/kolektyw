// Sneaking: how loud and how visible you are right now. The walking controls
// report how you move; the raid measures the light where you stand; guards,
// soldiers and residents read these two numbers (the maths is in detection.js),
// and the two HUD bars (stealthBars.js) show them as levels from 1 to 100.
import * as THREE from 'three';
import { NOISE, PICKUP_NOISE, TEAR_NOISE, pickupNoiseLevel, LIGHT, SURFACES, SLOW_WALK, CART_NOISE } from '../data/stealth.js';
import { openShare, torchExposure } from './lightEscape.js';
import { beamStrength, moveLevelOf } from './detection.js';
import { paneFactor } from './glass.js';

let noise = 0;          // 0..1, see data/stealth.js
let rawLight = 1;       // 0..1: the light on your spot before posture (measureLight, a few times a second)
let crouching = false;
let lying = false;     // V: prone (#147)
let covered = false;   // something solid right over your head (a wagon, a table)
let skyline = false;   // up on a wagon roof: an outline against the sky
let beamOnYou = 0;      // 0..1: a guard's torch beam on you right now (the HUD eye's pupil)
let torchSeen = 0;      // 0..1: your torch's give-away that shows outside (0 = off or shut in), see measureLight
let hidingIn = false;  // inside a wardrobe / locker / wagon (#152)
let movingNow = true;  // posture changes are instant, only the light itself is throttled
let runningNow = false;
let landTimer = 0;
let pickupTimer = 0;     // s left of the noise of a piece you just picked up
let pickupLevel = 0;
let tearTimer = 0;       // s left of the noise of a cable torn off a wall (cableSpots, pickup.js)
let bodyPoints = null; // [head, chest, knees] in the world, from playerBody.js
let surfaceFn = () => 'concrete'; // (x, z) -> floor id, set by the raid place you're in

// Which floor is under you (data/stealth.js SURFACES).
export function setSurfaceMap(fn) { surfaceFn = fn ?? (() => 'concrete'); }
export const surfaceAt = (x, z) => (SURFACES[surfaceFn(x, z)] ? surfaceFn(x, z) : 'concrete');

// The sky's say (src/world/sky.js): rain covers your noise, a bright moon or the day lights you a little.
let skyNoise = 1, skyLight = 0;
export function setSkyEffect({ noise: n = 1, light = 0 } = {}) { skyNoise = n; skyLight = light; }

export const currentNoise = () => noise * skyNoise;
// 0..1: the light on you x posture. Cheap: called every frame by the guards, the HUD and the network.
export function currentVisibility() {
  let light = rawLight;
  if (lying) light *= LIGHT.prone;
  else if (crouching) light *= LIGHT.crouch;
  if (covered) light *= LIGHT.covered;
  if (hidingIn) light *= LIGHT.hiding;
  if (skyline && !covered) light *= LIGHT.skyline; // (only reported outdoors, see playerControls setOutdoors)
  if (!movingNow) light *= LIGHT.still;
  light = Math.max(0, Math.min(1, light));
  // Torch on where the light gets out: you are lit up fully, posture doesn't help (a red filter caps it).
  // Shut in a wardrobe / locker the light stays inside.
  return hidingIn ? light : Math.max(light, torchSeen);
}
// 0 still, 1 walking, 2 running (detection.js): movement is what the corner of a guard's eye catches.
/** 0..1: how strongly a guard's torch beam lights you (the HUD eye's pupil shrinks). */
export const currentBeam = () => beamOnYou;
export const currentMoveLevel = () => moveLevelOf(movingNow, runningNow);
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
export function reportMovement({ moving, running, crouch, prone = false, under = false, ladder = false, vault = false, slide = false, ledge = 0, hiding = false, high = false, slow = false, dt, panting = 0, load = 0, x = 0, z = 0, cartLoad = -1 }) {
  crouching = crouch || prone;
  lying = prone;
  covered = under;
  skyline = high;
  hidingIn = hiding;
  movingNow = moving;
  runningNow = running && moving;
  landTimer = Math.max(0, landTimer - dt);
  let step = !moving ? NOISE.still : ledge ? ledge : vault ? NOISE.vault : ladder ? NOISE.ladder : slide ? NOISE.slide : prone ? NOISE.prone : crouch ? NOISE.crouch : running ? NOISE.run : slow ? SLOW_WALK.noise : NOISE.walk;
  if (step > 0 && !ladder && !vault && !ledge) step = Math.min(1, step * (1 + NOISE.load * load) * SURFACES[surfaceAt(x, z)].noise); // a heavy bag clanks; glass is loud, sand quiet
  // Pushing the scrap cart (cartLoad 0..1 = how full, -1 = not pushing): it rattles while you move, louder with load and on rough floors.
  if (cartLoad >= 0 && moving) step = Math.max(step, Math.min(1, (CART_NOISE.emptyLevel + (CART_NOISE.fullLevel - CART_NOISE.emptyLevel) * Math.min(1, cartLoad)) * (slow ? CART_NOISE.slowMul : 1) * SURFACES[surfaceAt(x, z)].noise));
  pickupTimer = Math.max(0, pickupTimer - dt);
  tearTimer = Math.max(0, tearTimer - dt);
  noise = Math.max(step, landTimer > 0 ? NOISE.land : 0, NOISE.panting * panting, pickupTimer > 0 ? pickupLevel : 0, tearTimer > 0 ? TEAR_NOISE.level : 0);
}

// You picked a piece up: a rustle or a clank, by weight. Shows on the HAŁAS bar, every guard in earshot hears it
// (their ears read currentNoise()), and 'raid:noise' kind 'pickup' tells the listeners that work from events.
// amount: 0..1 level of this pickup; scale: that as a share of the loudest pickup (for the radius tables).
export function reportPickup(weightKg) {
  pickupLevel = pickupNoiseLevel(weightKg);
  pickupTimer = PICKUP_NOISE.for;
  noise = Math.max(noise, pickupLevel); // right now, not at the next frame
  window.dispatchEvent(new CustomEvent('raid:noise', { detail: { kind: 'pickup', amount: pickupLevel, scale: pickupLevel / PICKUP_NOISE.maxLevel } }));
}

// Pulling scrap out of a heap (src/raid/scrapHeaps.js, #339): every clang the bar jumps to the tool's level (src/data/scrap.js
// EXTRACT_NOISE). A tool of kind 'pickup' tells the event listeners by scale (level / the loudest pickup), the grinder
// sends the same 'grinder' event as cutting a thick cable.
export function reportExtract({ level, hold, kind }) {
  pickupLevel = level;
  pickupTimer = hold;
  noise = Math.max(noise, level);
  window.dispatchEvent(new CustomEvent('raid:noise', { detail: kind === 'grinder' ? { kind } : { kind: 'pickup', amount: level, scale: level / PICKUP_NOISE.maxLevel } }));
}

// A cable torn off a wall (hold F): wire ripping out of the plaster. Loud on the HAŁAS bar and for everyone listening.
export function reportTear() {
  tearTimer = TEAR_NOISE.for;
  noise = Math.max(noise, TEAR_NOISE.level);
  window.dispatchEvent(new CustomEvent('raid:noise', { detail: { kind: 'tear', amount: TEAR_NOISE.level } }));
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
const _from = new THREE.Vector3();
const _to = new THREE.Vector3();
const _hit = new THREE.Vector3();
const _bd = new THREE.Vector3();
const _ray = new THREE.Ray();

// How much light gets along the straight line between two points: 1 = all, 0 = a solid box is in the way
// (the raid's colliders: walls, wagons, big things). A window in a wall lets it through (glass.js), a bit dimmer through glass.
function passes(from, to, boxes) {
  _bd.subVectors(to, from);
  const dist = _bd.length();
  if (dist < 0.05) return 1;
  _ray.set(from, _bd.divideScalar(dist));
  let k = 1;
  for (const b of boxes) {
    if (b.containsPoint(from) || b.containsPoint(to)) continue; // the box you stand in does not shade you
    if (_ray.intersectBox(b, _hit) && _hit.distanceTo(from) < dist - 0.05) {
      const g = b.panes ? paneFactor(from, to, b) : 0;
      if (g === 0) return 0;
      k *= g;
    }
  }
  return k;
}

// Is this light a guard's torch (the SpotLight in his model, guardModel.js)? Remembered on the light.
function isGuardTorch(o) {
  if (o.userData.guardTorch !== undefined) return o.userData.guardTorch;
  let p = o.parent;
  while (p && !p.userData?.parts) p = p.parent;
  return (o.userData.guardTorch = !!p && p.userData.parts.light === o);
}

// A light only counts if nothing solid is between it and you: try chest, head, knees (the first one reached is enough).
// Returns the share that arrives (0 = none, 1 = all; less through window glass).
function reaches(lightPos, pos, boxes) {
  if (!boxes?.length) return 1;
  const pts = bodyPoints ?? [pos];
  const order = bodyPoints ? [pts[1], pts[0], pts[2]] : pts;
  for (const pt of order) { const k = pt ? passes(lightPos, pt, boxes) : 0; if (k > 0) return k; }
  return 0;
}

// The lights of a scene, listed once in a while (the traverse is the expensive part, and lights don't come and go).
let listed = { scene: null, at: -1e9, lights: [] };
function lightsOf(scene) {
  const now = performance.now();
  if (listed.scene !== scene || now - listed.at > 2000) {
    const lights = [];
    scene.traverse((o) => { if (o.isLight) lights.push(o); });
    listed = { scene, at: now, lights };
  }
  return listed.lights;
}

// How lit is the spot at `pos` in `scene`? Lamps, the moon and the guards' torch beams light you
// when nothing solid (`colliders`: Box3 list) is in the way; your own flashlight (`own`) doesn't light
// you up, it gives you away (flashlightOn). Called a few times a second; posture is applied later, in currentVisibility().
export function measureLight(scene, pos, { own, flashlightOn, givesAway = 1, colliders = null, aim = null }) {
  let light = LIGHT.base + skyLight;
  beamOnYou = 0;
  for (const o of lightsOf(scene)) {
    if (o === own || o.userData.ownFill || !o.visible || o.intensity <= 0) continue;
    if (o.isDirectionalLight) {
      // The moon: only if you can see the sky from here (not under a wagon, not indoors).
      o.getWorldPosition(_p); o.target.getWorldPosition(_dir);
      _to.subVectors(_p, _dir).normalize().multiplyScalar(40).add(pos);
      const kMoon = reaches(_to, pos, colliders);
      if (!kMoon) continue;
      light += LIGHT.moon * o.intensity * kMoon;
      continue;
    }
    if (!o.isPointLight && !o.isSpotLight) continue;
    o.getWorldPosition(_p);
    const d2 = _p.distanceToSquared(pos);
    if (o.distance && d2 > o.distance * o.distance) continue;
    if (o.isSpotLight) { // only inside the beam
      o.target.getWorldPosition(_dir).sub(_p).normalize();
      _d.subVectors(pos, _p).normalize();
      if (_d.dot(_dir) < Math.cos(o.angle)) continue;
    }
    const kLamp = reaches(_from.copy(_p), pos, colliders);
    if (!kLamp) continue;
    if (o.isSpotLight && isGuardTorch(o)) {
      // A guard's torch: a beam on you lights you up almost fully, however far away he is.
      const beam = kLamp * beamStrength(Math.acos(Math.min(1, _d.dot(_dir))), o.angle, Math.sqrt(d2), o.distance || 30);
      light += beam;
      beamOnYou = Math.max(beamOnYou, Math.min(1, beam));
    } else light += kLamp * LIGHT.perLamp * o.intensity / (1 + d2);
  }
  // Your torch gives you away only if its light gets out (rays through the colliders, lightEscape.js).
  torchSeen = flashlightOn ? Math.min(1, givesAway) * torchExposure(openShare(pos, aim, colliders)) : 0;
  rawLight = light;
  return currentVisibility();
}
