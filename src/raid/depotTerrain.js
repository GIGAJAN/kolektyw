// What the guards' boots and the dog's paws stand on in the depot, as plain functions
// (x, z) -> height (null = nothing of mine here) and (x, z) -> how bad the going is (0..1).
// They mirror the built geometry (road slabs, plaza, ballast and sleepers, plank bridges,
// worn paths) so nobody sinks into a slab or floats over the ballast. guardAI.js takes the
// highest height and the worst roughness. Numbers match the builders: depotRoad.js (SURFACE),
// depotTrain.js createSiding (ballast, sleepers, rails), depot.js plankBridge.
import { polyDist } from './depotGround.js';
import { SURFACE } from './depotRoad.js';

const SLAB_HALF = 1.45;           // the road's slabs are 3 m across
const BALLAST_HALF = 1.6, SLEEPER_HALF = 1.3, RAIL_OFFSET = 0.7;   // GAUGE / 2
const PLAZA_Y = SURFACE - 0.002;  // the yard's paving, flush with the road
const PATH_Y = 0.006;             // trodden paths lie a few mm above the grass
const BRIDGE_Y = 0.066;           // plank tops (planks 0.05 thick centred at 0.04)

const toPts = (p) => p.map(([x, z]) => ({ x, z }));

/**
 * ditch: { x, half } and depthAt(x, z); bridges: z of each plank bridge; tracks: [{ line, ballastY }];
 * road: centre line; plaza: { x0, x1, z0, z1 }; paths: arrays of [x, z]; coal: { x, z } or null.
 */
export function createTerrain({ ditch, depthAt, bridges, tracks, road, plaza, paths = [], coal = null }) {
  const pathLines = paths.map(toPts);
  const onBridge = (x, z) => Math.abs(x - ditch.x) < ditch.half + 0.7 && bridges.some((bz) => z > bz - 0.55 && z < bz + 0.87);
  const onPlaza = (x, z) => x > plaza.x0 && x < plaza.x1 && z > plaza.z0 && z < plaza.z1;
  const onRoad = (x, z) => polyDist(x, z, road) < SLAB_HALF;
  const onPath = (x, z) => pathLines.some((l) => polyDist(x, z, l) < 0.5);

  const heightAt = (x, z) => {
    let h = null;
    const up = (v) => { if (h === null || v > h) h = v; };
    if (onRoad(x, z) || onPlaza(x, z)) up(PLAZA_Y);
    else if (onPath(x, z)) up(PATH_Y);
    if (onBridge(x, z)) up(BRIDGE_Y);
    for (const t of tracks) {
      const d = polyDist(x, z, t.line);
      // on the sleepers (their gaps average out); on the ballast shoulder only the ballast
      if (d < SLEEPER_HALF) up(0.105 + t.ballastY);
      else if (d < BALLAST_HALF) up(0.06 + 2 * t.ballastY);
    }
    return h;
  };

  const roughAt = (x, z) => {
    let r = 0.06;                                           // grass: a little worse than the slabs
    if (onRoad(x, z) || onPlaza(x, z) || onPath(x, z)) r = 0;
    if (onBridge(x, z)) return 0.2;                         // old planks: he watches his step
    const depth = -depthAt(x, z);
    if (depth > 0.12) r = Math.max(r, 0.95);                // wading the ditch
    else if (Math.abs(x - ditch.x) < ditch.half + 0.35) r = Math.max(r, 0.45);   // its muddy slopes
    for (const t of tracks) {
      const d = polyDist(x, z, t.line);
      if (d < BALLAST_HALF) r = Math.max(r, Math.abs(d - RAIL_OFFSET) < 0.14 ? 0.8 : 0.4);   // rails to step over, loose ballast
    }
    if (coal && Math.hypot(x - coal.x, z - coal.z) < 2.6) r = Math.max(r, 0.5);   // the skirt of the coal heap
    return r;
  };

  return { heightAt, roughAt };
}
