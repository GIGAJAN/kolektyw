// Rails, sleepers and ballast along the track centre lines (trackLayout.js), buffer stops, switch stands
// and the catenary over the main line. Everything repeated is instanced and cut into 40 m squares,
// so the camera only draws the squares it sees (docs/DEPOT_REBUILD.md section 4).
import * as THREE from 'three';
import { createZone, unitBox } from './kit.js';
import { overPit } from './pits.js';
import { MAP, TRACKS as T, PERF, BUILD_COLORS as C } from '../../data/depot2.js';

const SLEEPER_EVERY = 0.7;
const CATENARY_X = [-90, -45, 0, 45, 90];

/** Points every `step` metres along a polyline: { x, z, dx, dz } (dx, dz = unit direction). */
function resample(points, step) {
  const out = [];
  let carry = 0;
  for (let i = 1; i < points.length; i++) {
    const a = points[i - 1], b = points[i], len = Math.hypot(b.x - a.x, b.z - a.z);
    if (!len) continue;
    const dx = (b.x - a.x) / len, dz = (b.z - a.z) / len;
    for (let d = carry; d < len; d += step) out.push({ x: a.x + dx * d, z: a.z + dz * d, dx, dz });
    carry = ((carry - len) % step + step) % step;
  }
  return out;
}

export function createTracks({ scene, layout, colliders }) {
  const zone = createZone('tracks', { x0: -1e4, x1: 1e4, z0: -1e4, z1: 1e4 }, colliders); // always on: the squares cull themselves
  scene.add(zone.group);
  const cells = new Map(); // "cx,cz" -> { ballast, sleepers, rails }
  const cellOf = (x, z) => {
    const k = `${Math.floor(x / PERF.instanceCell)},${Math.floor(z / PERF.instanceCell)}`;
    if (!cells.has(k)) cells.set(k, { ballast: [], sleepers: [], rails: [] });
    return cells.get(k);
  };
  const g2 = T.gauge / 2;

  layout.tracks.forEach((track, ti) => {
    const lift = ti * 0.0015; // overlapping pieces near a turnout don't flicker
    const p = track.points;
    for (let i = 1; i < p.length; i++) {
      const a = p[i - 1], b = p[i], len = Math.hypot(b.x - a.x, b.z - a.z);
      if (!len) continue;
      const dx = (b.x - a.x) / len, dz = (b.z - a.z) / len, ry = -Math.atan2(dz, dx);
      const mx = (a.x + b.x) / 2, mz = (a.z + b.z) / 2, c = cellOf(mx, mz);
      if (!overPit(mx, mz)) c.ballast.push({ x: mx, y: 0.06 + lift, z: mz, ry, sx: len + 0.1, sy: 0.12, sz: 3.3 });
      for (const s of [-1, 1]) {
        c.rails.push({ x: mx - dz * g2 * s, y: 0.21 + lift, z: mz + dx * g2 * s, ry, sx: len + 0.06, sy: 0.14, sz: 0.09 });
      }
    }
    for (const s of resample(p, SLEEPER_EVERY)) {
      if (overPit(s.x, s.z)) continue;   // the works hall's inspection pits (#308): rails on the pit's walls, no bed
      cellOf(s.x, s.z).sleepers.push({ x: s.x, y: 0.1 + lift, z: s.z, ry: -Math.atan2(s.dz, s.dx), sx: 0.26, sy: 0.14, sz: 2.6 });
    }
    // Buffer stop: at the end of the list, or at the start for the graveyard's dead ends ('west').
    if (track.bufferStop) {
      const end = track.bufferStop === 'west' ? p[0] : p[p.length - 1];
      const prev = track.bufferStop === 'west' ? p[1] : p[p.length - 2];
      const dx = end.x - prev.x, dz = end.z - prev.z, l = Math.hypot(dx, dz) || 1;
      const ry = -Math.atan2(dz, dx);
      const bx = end.x + dx / l * 0.6, bz = end.z + dz / l * 0.6;
      const beam = zone.box(-0.5, 0.5, 0, 1, -0.5, 0.5, C.rust);   // a heavy beam across the rails, turned along the track
      beam.position.set(bx, 0.88, bz);
      beam.rotation.y = ry;
      beam.scale.set(0.3, 0.65, 2.4);
      zone.wall(bx - 0.5, bx + 0.5, 0, 1.3, bz - 1.2, bz + 1.2); // axis aligned is close enough for a small post
    }
  });

  for (const c of cells.values()) {
    zone.instances(unitBox, C.ballast, c.ballast);
    zone.instances(unitBox, C.sleeper, c.sleepers);
    zone.instances(unitBox, C.rail, c.rails);
  }

  // Switch stands (a lever and a lamp box) beside every turnout's toe.
  for (const t of layout.turnouts) {
    const nx = -Math.sin(t.head), nz = Math.cos(t.head);
    zone.box(t.x + Math.cos(t.head) * 1.0 - nx * 1.7 - 0.15, t.x + Math.cos(t.head) * 1.0 - nx * 1.7 + 0.15, 0, 0.5,
      t.z + Math.sin(t.head) * 1.0 - nz * 1.7 - 0.15, t.z + Math.sin(t.head) * 1.0 - nz * 1.7 + 0.15, C.steel, false, false);
  }

  // Catenary over the main line only: poles on its south side every 45 m, an arm, and a wire between them.
  const poles = CATENARY_X.map((x) => ({ x, y: 3.25, z: -3.2, sx: 0.35, sy: 6.5, sz: 0.35 }));
  const arms = CATENARY_X.map((x) => ({ x, y: 6.0, z: -1.6, sx: 0.2, sy: 0.2, sz: 3.4 }));
  const wires = [];
  for (let i = 1; i < CATENARY_X.length; i++) {
    const a = CATENARY_X[i - 1], b = CATENARY_X[i];
    wires.push({ x: (a + b) / 2, y: 5.5, z: 0, sx: b - a, sy: 0.05, sz: 0.05 });
  }
  const w0 = CATENARY_X[0], w1 = CATENARY_X[CATENARY_X.length - 1];
  wires.push({ x: (MAP.minX + w0) / 2, y: 5.5, z: 0, sx: w0 - MAP.minX, sy: 0.05, sz: 0.05 },
    { x: (w1 + MAP.maxX) / 2, y: 5.5, z: 0, sx: MAP.maxX - w1, sy: 0.05, sz: 0.05 });
  zone.instances(unitBox, C.steel, [...poles, ...arms, ...wires], false);
  for (const x of CATENARY_X) zone.wall(x - 0.18, x + 0.18, 0, 6.5, -3.38, -3.02);
  return { zone };
}
