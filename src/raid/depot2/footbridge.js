// The footbridge of the new depot (#306): one steel span from the platform over every track to the road at z 30,
// with railings (posts, top rail, mid rail), stairs with handrails at both ends and a pier. Numbers: PLACES.bridge.
import { PLACES as P, BUILD_COLORS as C } from '../../data/depot2.js';

// A bar sloped in the xy plane (stair handrails): from (xa, ya) to (xb, yb), thickness t, over z za..zb.
function tiltX(zone, xa, ya, xb, yb, za, zb, t, color) {
  const len = Math.hypot(xb - xa, yb - ya), ang = Math.atan2(yb - ya, xb - xa);
  const m = zone.box(-0.5, 0.5, -0.5, 0.5, -0.5, 0.5, color, false, false);
  m.scale.set(len, t, zb - za);
  m.rotation.z = ang;
  m.position.set((xa + xb) / 2, (ya + yb) / 2, (za + zb) / 2);
}

export function footbridge(zone) {
  const B = P.bridge, x0 = B.x - B.width / 2, x1 = B.x + B.width / 2, top = B.deck;
  zone.box(x0, x1, top - 0.35, top, B.zFrom, B.zTo, C.steel, true);                                  // the deck: one span, nothing between the tracks
  zone.box(x0, x1, top - 1.0, top - 0.35, B.zFrom + 6, B.zTo - 6, C.steel, false, false);             // a deeper girder in the middle
  zone.box(x0 + 0.1, x1 - 0.1, top, top + 0.02, B.zFrom, B.zTo, C.rust, false, false);                // a rusty plate strip along the walkway
  zone.box(B.x - 0.4, B.x + 0.4, 0, top - 0.35, 16, 16.8, C.darkConcrete, true);                     // one pier, north of the tracks
  zone.box(B.x - 0.55, B.x + 0.55, top - 0.9, top - 0.35, 16 - 0.1, 16.9, C.steel, false, false);    // its cap under the girder
  // Railings: a post every 1.7 m, a top rail and a mid rail. Colliders (#452): one box per side (and across both ends),
  // as high as the top rail only (1.1 m), and only along the rail that exists: the west side stops where the stairs join.
  const RAIL_H = 1.1;
  const rail = (a, b, zFrom, zTo) => { // a..b = x range of the thin rail side; along z
    zone.box(a, b, top + 0.95, top + 1.05, zFrom, zTo, C.rust, false, false);
    zone.box(a, b, top + 0.5, top + 0.56, zFrom, zTo, C.rust, false, false);
    for (let z = zFrom; z <= zTo + 0.01; z += 1.7) zone.box(a - 0.01, b + 0.01, top, top + 1.05, z - 0.03, z + 0.03, C.steel, false, false);
    zone.wall(a, b, top, top + RAIL_H, zFrom, zTo);
  };
  rail(x1 - 0.06, x1, B.zFrom, B.zTo);                                                                // east side
  rail(x0, x0 + 0.06, B.zFrom + 1.8, B.zTo - 1.8);                                                    // west side, open where the stairs join
  for (const [z0, z1] of [[B.zFrom, B.zFrom + 0.06], [B.zTo - 0.06, B.zTo]]) {                        // the two ends
    zone.box(x0, x1, top + 0.95, top + 1.05, z0, z1, C.rust, false, false);
    zone.wall(x0, x1, top, top + RAIL_H, z0, z1);
  }
  // Stairs going down westwards at both ends: one box per step (a collider each, rise < step height 0.4).
  const stairs = (zFrom, zTo, baseY, steps) => {
    const rise = (top - baseY) / (steps + 1); // the first step down from the deck, the last one a rise above the ground
    for (let k = 1; k <= steps; k++) zone.box(x0 - k * B.run, x0 - (k - 1) * B.run, baseY, top - k * rise, zFrom, zTo, C.concrete, true, false);
    // handrails on both sides, on little posts. Collider (#452): one box per step that follows the slope of the bar
    // (not one slab from the foot to the deck), so a 1 m rail over the step blocks and nothing above it does
    const xEnd = x0 - steps * B.run, yEnd = top - steps * rise;
    for (const [za, zb] of [[zFrom, zFrom + 0.06], [zTo - 0.06, zTo]]) {
      tiltX(zone, x0, top + 1.0, xEnd, yEnd + 1.0, za, zb, 0.07, C.rust);
      for (let k = 0; k <= steps; k += 4) {
        const x = x0 - k * B.run, y = top - k * rise;
        zone.box(x - 0.03, x + 0.03, y, y + 1.0, za, zb, C.steel, false, false);
      }
      for (let k = 1; k <= steps; k++) zone.wall(x0 - k * B.run, x0 - (k - 1) * B.run, top - k * rise - 0.02, top - (k - 0.5) * rise + 1.05, za, zb);
    }
  };
  // South stairs: from the platform (0.76) up; 20 steps of ~0.32 m. North stairs: from the ground, 23 steps.
  stairs(B.zFrom, B.zFrom + 1.8, P.platform.h, 20);
  stairs(B.zTo - 1.8, B.zTo, 0, 23);
}
