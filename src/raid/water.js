// Water zones: flat areas with a surface height (the depot ditch, later any pond).
// A place registers its zones (raidLocation.js: made.waterZones); the walking controls, the footstep
// sounds and the floor map ask how deep the water is at a spot. No allocation per call: cheap enough for every frame.
import { WATER } from '../data/water.js';

let zones = [];                       // [{ x0, x1, z0, z1, level, floorAt }]
// floorAt(x, z) -> ground height under the water (null = 0); level = the water surface height.
export function setWaterZones(list) { zones = list ?? []; }

// Result of the last sampleWater call (reused, never reallocated): depth at the feet, surface height.
export const WATER_NOW = { depth: 0, surface: 0 };

// How deep is the water at (x, z)? feetY: where your feet really are (jumping); omit it to use the ground.
export function sampleWater(x, z, feetY = null) {
  WATER_NOW.depth = 0;
  for (let i = 0; i < zones.length; i++) {
    const w = zones[i];
    if (x < w.x0 || x > w.x1 || z < w.z0 || z > w.z1) continue;
    const floor = feetY ?? w.floorAt?.(x, z) ?? 0;
    const d = w.level - floor;
    if (d > WATER_NOW.depth) { WATER_NOW.depth = d; WATER_NOW.surface = w.level; }
  }
  return WATER_NOW.depth;
}
export const waterDepthAt = (x, z, feetY = null) => sampleWater(x, z, feetY);

// Piecewise-linear lookup in a [[depth, value], ...] table from data/water.js.
export function byDepth(table, d) {
  if (d <= table[0][0]) return table[0][1];
  for (let i = 1; i < table.length; i++) {
    if (d <= table[i][0]) {
      const a = table[i - 1], b = table[i];
      return a[1] + (b[1] - a[1]) * (d - a[0]) / (b[0] - a[0]);
    }
  }
  return table[table.length - 1][1];
}

// The tint over the screen while the camera is under the surface: one div, only its opacity changes.
// Colour: the ditch-water green-grey #262b22 from the moodboard palette.
export function createWaterTint() {
  const el = document.createElement('div');
  el.style.cssText = `position:fixed;inset:0;z-index:5;pointer-events:none;opacity:0;display:none;
    background:linear-gradient(to top,rgba(38,43,34,1),rgba(38,43,34,.85) 60%,rgba(43,37,32,.8))`;
  document.body.appendChild(el);
  let shown = 0;
  return {
    // under: metres the eyes are below the surface (<= 0 = above it)
    set(under) {
      const v = under > 0 ? Math.min(1, under / WATER.tintFade) * WATER.tintMax : 0;
      if (v === shown) return;
      shown = v;
      el.style.opacity = v;
      el.style.display = v > 0 ? 'block' : 'none';
    },
  };
}
