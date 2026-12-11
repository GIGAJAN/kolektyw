// Depot 6 walls (#376): every building is a list of rectangles. Where two rectangles touch there is ONE
// shared wall (full height of the taller; parts of one building are open to each other up to the lower roof),
// the rest are outer walls inside the rectangle. Doors are gaps with a lintel above (wall() from worksKit).
import { wall } from '../depot2/worksKit.js';
import { ROADS } from '../../data/depot6/areas.js';
import * as S from '../../data/depot6/shells.js';

/** Look an id up in a map whose keys may end in '*' (prefix match). */
export function lookup(map, id) {
  if (id in map) return map[id];
  for (const k of Object.keys(map)) if (k.endsWith('*') && id.startsWith(k.slice(0, -1))) return map[k];
  return undefined;
}

const EPS = 0.02;
/** Rectangles of one wall-building: { id, idx, x0..z1, h, color, zone, item }. */
export function rectsOf(item) {
  const parts = item.parts ?? [item.rect];
  const color = S.COLOR[lookup(S.WALL_COLOR, item.id) ?? 'brick'];
  return parts.map((p, idx) => ({
    id: item.id, idx, item, x0: p.x0, x1: p.x1, z0: p.z0, z1: p.z1, color,
    h: S.PART_HEIGHT[item.id]?.[idx] ?? lookup(S.HEIGHT, item.id) ?? S.HEIGHT_DEFAULT,
    T: lookup(S.WALL_COLOR, item.id) === 'rust' ? S.GARAGE_DOOR.thick : S.WALL_T,   // thin sheet walls, so a 2.4 m gap fits a 3 m garage
  }));
}

const SIDES = [
  { n: 'W', axis: 'z', max: false, c: (r) => r.x0, lo: (r) => r.z0, hi: (r) => r.z1, opp: (o) => o.x1 },
  { n: 'E', axis: 'z', max: true, c: (r) => r.x1, lo: (r) => r.z0, hi: (r) => r.z1, opp: (o) => o.x0 },
  { n: 'S', axis: 'x', max: false, c: (r) => r.z0, lo: (r) => r.x0, hi: (r) => r.x1, opp: (o) => o.z1 },
  { n: 'N', axis: 'x', max: true, c: (r) => r.z1, lo: (r) => r.x0, hi: (r) => r.x1, opp: (o) => o.z0 },
];
const along = (axis, o) => (axis === 'z' ? [o.z0, o.z1] : [o.x0, o.x1]);

/**
 * Cut every rectangle side into segments: kind 'outer' (stands inside the rect), 'shared' (two buildings
 * touch: one wall on the line) or 'step' (two parts of one building: only the part above the lower roof).
 */
export function layout(rects) {
  const segs = [];
  for (const r of rects) {
    for (const s of SIDES) {
      const c = s.c(r), lo = s.lo(r), hi = s.hi(r), cover = [];
      for (const o of rects) {
        if (o === r || Math.abs(s.opp(o) - c) > EPS) continue;
        const [o0, o1] = along(s.axis, o), a = Math.max(lo, o0), b = Math.min(hi, o1);
        if (b - a < EPS) continue;
        cover.push([a, b]);
        if (!s.max) continue;   // the max side of a pair builds the shared wall once
        const same = o.id === r.id;
        const tall = r.h >= o.h ? r : o;
        if (same && Math.abs(r.h - o.h) < 0.01) continue;
        segs.push({ kind: same ? 'step' : 'shared', axis: s.axis, c, a0: a, a1: b, r, base: same ? Math.min(r.h, o.h) : 0, h: tall.h, color: tall.color, T: r.T, owner: r });
      }
      cover.sort((p, q) => p[0] - q[0]);
      let from = lo;
      for (const [a, b] of cover.concat([[hi, hi]])) {
        if (a - from > EPS) segs.push({ kind: 'outer', axis: s.axis, c, a0: from, a1: a, r, side: s.n, base: 0, h: r.h, color: r.color, T: r.T, owner: r });
        from = Math.max(from, b);
      }
    }
  }
  return segs;
}

/** Normalise a data door [x0, z0, x1, z1, 'gate'|metres?] to { axis, c, a, b, top, x, z }. */
export function normDoor(d, wallH) {
  const [x0, z0, x1, z1, kind] = d;
  const axis = Math.abs(x0 - x1) < 1e-6 ? 'z' : 'x';
  const top = typeof kind === 'number' ? kind
    : kind === 'gate' ? (wallH < S.DOOR.lowWall ? S.DOOR.gateTopLow : S.DOOR.gateTop) : S.DOOR.top;
  const a = axis === 'z' ? Math.min(z0, z1) : Math.min(x0, x1), b = axis === 'z' ? Math.max(z0, z1) : Math.max(x0, x1);
  const c = axis === 'z' ? x0 : z0;
  return { axis, c, a, b, top, x: axis === 'z' ? c : (a + b) / 2, z: axis === 'z' ? (a + b) / 2 : c };
}

// ---- doors for buildings that have none in the data ----
function roadDist(x, z) {
  let best = Infinity;
  for (const r of ROADS) {
    let d;
    if (r.rect) d = Math.hypot(Math.max(r.rect.x0 - x, 0, x - r.rect.x1), Math.max(r.rect.z0 - z, 0, z - r.rect.z1));
    else {
      d = Infinity;
      for (let i = 0; i + 1 < r.pts.length; i++) {
        const [ax, az] = r.pts[i], [bx, bz] = r.pts[i + 1], dx = bx - ax, dz = bz - az;
        const t = Math.max(0, Math.min(1, ((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz)));
        d = Math.min(d, Math.hypot(x - ax - t * dx, z - az - t * dz) - r.w / 2);
      }
    }
    best = Math.min(best, d);
  }
  return best;
}
const mid = (s) => ({ x: s.axis === 'z' ? s.c : (s.a0 + s.a1) / 2, z: s.axis === 'z' ? (s.a0 + s.a1) / 2 : s.c });

/**
 * All doors: from the data (item.doors, BACK.doors...), the loco shed's track gaps, garage gaps, and one
 * 1.2 m door in the wall facing the nearest road for every building that has none. Returns { doors, chosen }.
 */
export function makeDoors(items, segs) {
  const doors = [], chosen = [];
  const outerOf = (id) => segs.filter((s) => s.kind === 'outer' && s.r.id === id);
  for (const it of items) {
    const h = lookup(S.HEIGHT, it.id) ?? S.HEIGHT_DEFAULT;
    const own = [...(it.doors ?? []), ...(S.EXTRA_DOORS[it.id] ?? [])].map((d) => normDoor(d, h));
    if (own.length) { doors.push(...own); continue; }
    const g = Object.keys(S.GARAGE_DOOR.side).find((k) => it.id.startsWith(k));
    if (g) {   // a 2.4 m gap in the wall facing the alley
      const side = S.GARAGE_DOOR.side[g], r = rectsOf(it)[0];
      const x = (r.x0 + r.x1) / 2, w = S.GARAGE_DOOR.width / 2;
      doors.push({ axis: 'x', c: side === 'N' ? r.z1 : r.z0, a: x - w, b: x + w, top: S.GARAGE_DOOR.top, x, z: side === 'N' ? r.z1 : r.z0 });
      continue;
    }
    if (S.DOOR_OVERRIDE[it.id]) { doors.push(normDoor(S.DOOR_OVERRIDE[it.id], h)); continue; }
    let best = null;
    for (const s of outerOf(it.id)) {
      if (s.a1 - s.a0 < S.DOOR.autoWidth + 0.8) continue;
      const m = mid(s), d = roadDist(m.x, m.z);
      if (!best || d < best.d - 0.01 || (Math.abs(d - best.d) <= 0.01 && s.a1 - s.a0 > best.s.a1 - best.s.a0)) best = { s, d, m };
    }
    if (!best) { console.warn('depot6 shells: no wall for a door on', it.id); continue; }
    const w = S.DOOR.autoWidth / 2, { s, m } = best;
    const a = (s.a0 + s.a1) / 2;
    doors.push({ axis: s.axis, c: s.c, a: a - w, b: a + w, top: S.DOOR.top, x: m.x, z: m.z });
    chosen.push(`${it.id}: ${s.side} wall (road ${best.d.toFixed(1)} m)`);
  }
  return { doors, chosen };
}

/** Build the wall boxes (and colliders through the zone) for every segment. zoneOf(rect) -> zone. */
export function emitWalls(segs, doors, zoneOf) {
  const { PILASTER: P } = S;
  for (const s of segs) {
    if (s.base > 0 && s.h <= s.base) continue;
    const zone = zoneOf(s.owner);
    const ops = s.kind === 'step' ? [] : doors
      .filter((d) => d.axis === s.axis && Math.abs(d.c - s.c) < 0.05 && Math.min(d.b, s.a1) - Math.max(d.a, s.a0) > 0.05)
      .map((d) => ({ a: Math.max(d.a, s.a0), b: Math.min(d.b, s.a1), top: Math.min(d.top, s.h - 0.3) }))
      .sort((p, q) => p.a - q.a);
    let c0, c1;
    if (s.kind === 'outer') [c0, c1] = s.side === 'W' || s.side === 'S' ? [s.c, s.c + s.T] : [s.c - s.T, s.c];
    else [c0, c1] = [s.c - s.T / 2, s.c + s.T / 2];
    wall(zone, s.axis, s.a0, s.a1, c0, c1, s.h - s.base, s.color, ops, true, s.base);
    // darker pilasters on the long outer faces of tall brick buildings
    if (s.kind !== 'outer' || s.color !== S.COLOR.brick || s.h < P.minH || s.a1 - s.a0 < 2 * P.every) continue;
    const out = s.side === 'W' || s.side === 'S' ? -1 : 1;
    for (let a = s.a0 + P.every / 2; a < s.a1 - P.along; a += P.every) {
      if (ops.some((o) => a > o.a - P.along - 0.3 && a < o.b + P.along + 0.3)) continue;
      const f = s.c + (out > 0 ? 0 : -P.out), g = s.c + (out > 0 ? P.out : 0);
      if (s.axis === 'z') zone.box(f, g, 0, s.h, a - P.along / 2, a + P.along / 2, S.COLOR.brickDark, false);
      else zone.box(a - P.along / 2, a + P.along / 2, 0, s.h, f, g, S.COLOR.brickDark, false);
    }
  }
}
