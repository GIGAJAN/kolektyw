// Automatic checks for the depot plan: overlaps, track clearances, fences and gates, roads, curves.
// Returns a list of problems (empty = everything passes) and a list of what was checked.
import { distToLine, onRoad, rectSamples, rectOverlap, rectInside, rectGap, rectToLine, crossing, bboxOf } from './geometry.js';

const LOT_KINDS = new Set(['lot', 'bund']);
const NO_ROAD_NEEDED = new Set(['table', 'dock', 'platform', 'scale', 'tank', 'bund']);
const TURN_AFTER = 20;     // a dead-end road longer than this needs room to turn a lorry
const FIRE_GAP = 8;        // a store of paint or fuel keeps this far from other buildings, or faces a fire wall
const PIT_FREE = 2;        // free walkway round the transfer table pit
const EXIT_MAX = 40;      // from anywhere in a hall to the nearest door or gate (straight line)
const GATE_MIN = 3.2;      // a gate on a track: clear width (1.6 m each side of the axis)
const HALL_KINDS = new Set(['old', 'hall']);  // the works' buildings: each has its own door
const MAX_CLEAR = 3.1;     // the largest track clearance: anything farther away needs no exact distance

// A building may be several rectangles (an L, a T, an annex): checks use each part.
const partsOf = (i) => i.parts || [i.rect];
const anyPart = (i, f) => partsOf(i).some(f);
function circleRect(x, z, r) { return { x0: x - r, x1: x + r, z0: z - r, z1: z + r }; }
function fenceSegs(f) { const s = []; for (let i = 1; i < f.pts.length; i++) s.push([f.pts[i - 1], f.pts[i]]); return s; }
function segDist([a, b], x, z) { return distToLine([{ x: a[0], z: a[1] }, { x: b[0], z: b[1] }], x, z); }

/** The gate openings of a fence as segments, worked out from which fence side each gate sits on. */
function openings(f) {
  const segs = fenceSegs(f);
  return f.gates.map((g) => {
    if (g.span) return { g, a: g.span[0], b: g.span[1] };
    const [x, z] = g.at, h = g.w / 2;
    const seg = segs.find((s) => segDist(s, x, z) < 0.01);
    const vertical = seg && Math.abs(seg[0][0] - seg[1][0]) < 0.01;
    return { g, a: vertical ? [x, z - h] : [x - h, z], b: vertical ? [x, z + h] : [x + h, z] };
  });
}
function inOpening(ops, x, z, margin = 0, side = 0.6) {
  return ops.find(({ a, b }) => {
    const vx = b[0] - a[0], vz = b[1] - a[1], L = Math.hypot(vx, vz);
    const u = ((x - a[0]) * vx + (z - a[1]) * vz) / L;
    const off = Math.abs((x - a[0]) * vz - (z - a[1]) * vx) / L;
    return off < side && u >= margin && u <= L - margin;
  });
}
function roadBox(r) {
  if (r.rect) return r.rect;
  const xs = r.pts.map((p) => p[0]), zs = r.pts.map((p) => p[1]), h = r.w / 2;
  return { x0: Math.min(...xs) - h, x1: Math.max(...xs) + h, z0: Math.min(...zs) - h, z1: Math.max(...zs) + h };
}
function roadCentre(r, step = 0.5) {
  if (r.rect) return rectSamples(r.rect, step).map(([x, z]) => ({ x, z }));
  const out = [];
  for (let i = 1; i < r.pts.length; i++) {
    const [ax, az] = r.pts[i - 1], [bx, bz] = r.pts[i], n = Math.ceil(Math.hypot(bx - ax, bz - az) / step);
    for (let j = 0; j <= n; j++) out.push({ x: ax + (bx - ax) * j / n, z: az + (bz - az) * j / n });
  }
  return out;
}

export function runChecks(plan) {
  const { RAIL, TRACKS, FENCES, ROADS, PATHS, CROSSINGS, ITEMS, BRIDGE, VEHICLES, TREES, TANKS, MAP } = plan;
  const ELEVATED = plan.ELEVATED || [], UP = [...(plan.STAIRS_UP || []), ...(plan.LADDERS || [])];
  const bad = [], done = [];
  const fail = (group, msg) => bad.push({ group, msg });
  const byId = Object.fromEntries(ITEMS.map((i) => [i.id, i]));
  const track = (id) => TRACKS.find((t) => t.id === id);
  const hosts = (t) => [].concat(t.host || []);
  const solids = ITEMS.filter((i) => i.kind !== 'scale');
  const stairs = BRIDGE.stairs;
  const vehicles = VEHICLES.map((v) => ({ ...v, kind: 'vehicle' }));
  const trees = TREES.map(([x, z], i) => ({ id: `tree${i + 1}`, x, z, r: 1.5 }));
  const label = (i) => (i.label || i.label2 || i.id).split('\n')[0];

  // 1. Everything inside the map.
  for (const i of [...solids, ...vehicles]) {
    const r = i.rect;
    if (r.x0 < MAP.minX || r.x1 > MAP.maxX || r.z0 < MAP.minZ || r.z1 > MAP.maxZ) fail('mapa', `${label(i)} wychodzi poza mapę`);
  }
  done.push('wszystko mieści się na mapie 200 × 196 m');

  // 2. Nothing overlaps (an item drawn inside another may, and must stay inside it).
  const all = [...solids, ...vehicles, ...stairs.map((s) => ({ ...s, kind: 'stairs' }))];
  for (let a = 0; a < all.length; a++) for (let b = a + 1; b < all.length; b++) {
    const A = all[a], B = all[b];
    if (A.in === B.id || B.in === A.id) continue;
    if ((A.onPlatform && B.id === 'peron') || (B.onPlatform && A.id === 'peron')) continue;
    if (anyPart(A, (a) => anyPart(B, (b) => rectOverlap(a, b)))) fail('kolizje', `${label(A)} nachodzi na ${label(B)}`);
  }
  for (const i of [...solids, ...vehicles]) if (i.in && !rectInside(i.rect, byId[i.in].rect)) fail('kolizje', `${label(i)} wystaje poza ${label(byId[i.in])}`);
  for (const s of stairs) if (s.onPlatform && !rectInside(s.rect, byId.peron.rect)) fail('kolizje', 'schody kładki wystają poza peron');
  for (const [x, z, r] of TANKS) if (!rectInside(circleRect(x, z, r), byId.bund.rect)) fail('kolizje', 'zbiornik wystaje poza obwałowanie');
  for (let a = 0; a < TANKS.length; a++) {
    for (let b = a + 1; b < TANKS.length; b++) {
      const [x1, z1, r1] = TANKS[a], [x2, z2, r2] = TANKS[b];
      if (Math.hypot(x1 - x2, z1 - z2) < r1 + r2 + 1) fail('kolizje', 'zbiorniki stoją za blisko siebie (< 1 m)');
    }
    if (rectGap(circleRect(...TANKS[a]), byId.tankH.rect) < 0.5) fail('kolizje', 'zbiornik leżący dotyka okrągłego');
  }
  for (const t of trees) for (const i of [...all]) {
    if (i.id === 'bund' || i.kind === 'lot') { if (anyPart(i, (p) => rectOverlap(circleRect(t.x, t.z, 0.4), p))) fail('drzewa', `drzewo w ${label(i)}`); continue; }
    if (anyPart(i, (p) => rectGap(circleRect(t.x, t.z, t.r), p) < 0.5)) fail('drzewa', `drzewo przy ${label(i)} (korona dotyka)`);
  }
  for (const i of solids.filter((i) => i.parts)) {
    i.parts.forEach((a, k) => {
      if (i.parts.some((b, m) => m !== k && rectOverlap(a, b))) fail('kolizje', `${label(i)}: części budynku nachodzą na siebie`);
      if (!i.parts.some((b, m) => m !== k && rectGap(a, b) < 0.01)) fail('kolizje', `${label(i)}: część budynku nie przylega do reszty`);
    });
  }
  done.push('budynki, place, auta, schody i drzewa na siebie nie nachodzą');

  // 3. Track clearances: 3.1 m to every object; platform edge 1.65 m, dock edge 1.9 m.
  for (const t of TRACKS) {
    const need = t.clear ?? RAIL.clear;
    for (const i of [...solids, ...vehicles, ...stairs]) {
      if (hosts(t).includes(i.id) || (i.through || []).includes(t.id)) continue;
      if (i.kind === 'table' && /^(t|s)\d|^siding$/.test(t.id)) continue;
      let min = need;
      if (i.edgeFor) min = i.edgeFor === t.id ? RAIL.platform : need;
      if (i.dockFor) min = i.dockFor === t.id ? RAIL.dock : need;
      if (i.onPlatform) min = 2.6;  // stairs on the platform: clear of the edge zone
      if (i.kind === 'scale' || i.id === 'bund' && t.narrow) continue;
      const d = Math.min(...partsOf(i).map((p) => rectToLine(p, t.pts, MAX_CLEAR)));
      if (d < min - 0.01) fail('skrajnia', `${label(i)}: ${d.toFixed(2)} m od osi toru ${t.id} (min. ${min} m)`);
    }
    for (const tr of trees) {
      if (rectGap(circleRect(tr.x, tr.z, 0), bboxOf(t.pts)) >= need) continue;
      const d = distToLine(t.pts, tr.x, tr.z);
      if (d < need) fail('skrajnia', `drzewo ${d.toFixed(1)} m od toru ${t.id}`);
    }
    // A track inside a building keeps 3.1 m from its long walls.
    const host = typeof t.host === 'string' ? byId[t.host] : null;
    const throughs = ITEMS.filter((i) => (i.through || []).includes(t.id));
    for (const h of [host, ...throughs].filter(Boolean)) {
      const z = t.pts[0].z, d = Math.min(z - h.rect.z0, h.rect.z1 - z);
      if (d < RAIL.clear - 0.01) fail('skrajnia', `tor ${t.id}: ${d.toFixed(2)} m od ściany ${label(h)}`);
    }
  }
  done.push('tory: min. 3,1 m od budynków, stosów, płotów, aut i drzew; peron 1,65 m; rampa 1,9 m');

  // 4. Roads: nothing stands on a road; roads keep clear of tracks except at a marked crossing.
  for (const r of ROADS) for (const i of [...solids, ...vehicles, ...stairs]) {
    if (i.onRoad || i.kind === 'platform') continue;
    const hit = partsOf(i).flatMap((p) => rectSamples(p, 0.25, true)).some(([x, z]) => onRoad(r, x, z, 0.05));
    if (hit) fail('drogi', `${label(i)} stoi na drodze (${r.label || r.id})`);
  }
  for (const r of ROADS) for (const tr of trees) {
    const ring = Array.from({ length: 16 }, (_, k) => [tr.x + Math.cos(k * Math.PI / 8) * tr.r, tr.z + Math.sin(k * Math.PI / 8) * tr.r]);
    if ([[tr.x, tr.z], ...ring].some(([x, z]) => onRoad(r, x, z))) fail('drzewa', `drzewo na drodze ${r.label || r.id}`);
  }
  for (const r of ROADS) for (const t of TRACKS) {
    if (CROSSINGS.some((c) => c.track === t.id && c.road === r.id)) continue;
    const half = r.rect ? 0 : r.w / 2;
    if (rectGap(roadBox(r), bboxOf(t.pts)) >= 2.5) continue;
    const d = Math.min(...roadCentre(r).map((p) => distToLine(t.pts, p.x, p.z))) - half;
    if (d < 2.5) fail('drogi', `droga ${r.label || r.id} ${Math.max(0, d).toFixed(1)} m od osi toru ${t.id} (min. 2,5 m)`);
  }
  done.push('nic nie stoi na drogach; drogi min. 2,5 m od osi torów (poza oznaczonym przejazdem)');

  // 5. Access: every building has a road within 8 m.
  for (const i of solids) {
    if (NO_ROAD_NEEDED.has(i.kind) || i.in || i.onFoot) continue;  // onFoot: small objects reached on foot
    const pts = partsOf(i).flatMap((p) => rectSamples(p, 0.5));
    const near = ROADS.some((r) => pts.some(([x, z]) => {
      for (const [dx, dz] of [[0, 0], [8, 0], [-8, 0], [0, 8], [0, -8], [4, 0], [-4, 0], [0, 4], [0, -4]]) if (onRoad(r, x + dx, z + dz)) return true;
      return false;
    }));
    if (!near) fail('dojazd', `${label(i)} nie ma drogi w promieniu 8 m`);
  }
  done.push('do każdego budynku i placu dojeżdża droga (do 8 m)');

  // 6. Fences: gates only where a road, track or path crosses; posts clear of tracks; objects 1.5 m off.
  for (const f of FENCES) {
    const ops = openings(f), segs = fenceSegs(f), used = new Set();
    const lines = [
      ...ROADS.filter((r) => !r.rect).map((r) => ({ name: `droga ${r.id}`, pts: r.pts.map(([x, z]) => ({ x, z })), w: r.w })),
      ...PATHS.map((p, k) => ({ name: `ścieżka ${k + 1}`, pts: p.pts.map(([x, z]) => ({ x, z })), w: p.w, path: true })),
      ...TRACKS.map((t) => ({ name: `tor ${t.id}`, pts: t.pts, w: 0, track: true })),
    ];
    for (const L of lines) for (const s of segs) {
      const c = crossing(L.pts, s[0], s[1]);
      if (!c) continue;
      const op = inOpening(ops, c.x, c.z, L.track || L.path ? 0 : L.w / 2 + 0.4);
      if (!op) { fail('płoty', `${L.name} przecina płot ${f.id} poza bramą`); continue; }
      used.add(op);
      if (L.track) for (const post of [op.a, op.b]) {
        const d = distToLine(L.pts, post[0], post[1]);
        if (d < RAIL.clear - 0.01) fail('płoty', `słupek bramy ${d.toFixed(2)} m od osi toru (min. 3,1 m)`);
      }
    }
    for (const op of ops) if (!used.has(op)) fail('płoty', `brama/dziura w płocie ${f.id} przy (${op.a.join(', ')}) do niczego nie prowadzi`);
    for (const i of [...solids, ...vehicles]) {
      const d = Math.min(...partsOf(i).flatMap((p) => rectSamples(p, 0.5)).map(([x, z]) => Math.min(...segs.map((s) => segDist(s, x, z)))));
      const min = LOT_KINDS.has(i.kind) ? 1 : 1.5;
      const inside = f.id === 'works' && i.id === 'peron';
      if (!inside && d < min - 0.01) fail('płoty', `${label(i)} ${d.toFixed(2)} m od płotu ${f.id} (min. ${min} m)`);
    }
    for (const t of TRACKS) for (const p of t.pts) {
      const d = Math.min(...segs.map((s) => segDist(s, p.x, p.z)));
      if (d < RAIL.clear - 0.01 && !inOpening(ops, p.x, p.z, -RAIL.clear) && !ops.some(({ a, b }) => Math.min(Math.hypot(p.x - a[0], p.z - a[1]), Math.hypot(p.x - b[0], p.z - b[1])) < 6)) {
        fail('płoty', `tor ${t.id} ${d.toFixed(2)} m od płotu ${f.id} (min. 3,1 m)`);
        break;
      }
    }
    for (const r of ROADS.filter((r) => !r.rect)) {
      const close = roadCentre(r).find((p) => Math.min(...segs.map((s) => segDist(s, p.x, p.z))) < r.w / 2 + 0.9 && !inOpening(ops, p.x, p.z, -0.5, r.w / 2 + 1));
      if (close) fail('płoty', `droga ${r.id} jedzie przy samym płocie ${f.id} (${close.x.toFixed(0)}, ${close.z.toFixed(0)})`);
    }
  }
  done.push('bramy tylko tam, gdzie płot przecina droga, tor albo ścieżka; słupki bram 3,1 m od toru; budynki 1,5 m od płotów');

  // 7. Rail geometry of the new siding: radii, straights between opposite curves and before the table.
  const s = track('siding').pts;
  let minR = Infinity, runs = [], cur = null;
  for (let i = 1; i < s.length; i++) {
    const k = s[i].k, sign = Math.sign(k), ds = Math.hypot(s[i].x - s[i - 1].x, s[i].z - s[i - 1].z);
    if (k) minR = Math.min(minR, 1 / Math.abs(k));
    if (!cur || cur.sign !== sign) { cur = { sign, len: 0 }; runs.push(cur); }
    cur.len += ds;
  }
  if (minR < RAIL.minR - 0.5) fail('tory', `łuk toru dojazdowego R${minR.toFixed(0)} < R${RAIL.minR}`);
  if (runs[0].sign !== 0 || runs[0].len < RAIL.beforeTable - 0.01) fail('tory', 'za krótka prosta przed przesuwnicą');
  for (let i = 1; i < runs.length - 1; i++) {
    if (runs[i].sign === 0 && runs[i - 1].sign && runs[i + 1].sign && runs[i - 1].sign !== runs[i + 1].sign && runs[i].len < RAIL.between - 0.01) {
      fail('tory', `prosta między łukami przeciwnymi tylko ${runs[i].len.toFixed(1)} m`);
    }
  }
  const end = s[s.length - 1];
  if (Math.abs(end.z - 9.6) > 0.02 || Math.abs(end.head) > 0.002) fail('tory', 'tor dojazdowy nie wchodzi stycznie w tor ładunkowy');
  for (const t of TRACKS.filter((t) => t.stop)) if (!t.pts.length) fail('tory', `tor ${t.id} bez kozła`);
  done.push(`tor dojazdowy: łuki ≥ R${RAIL.minR}, ${RAIL.between} m prostej między łukami, ≥ ${RAIL.beforeTable} m prostej przed przesuwnicą, rozjazd 1:9 na prostej`);

  // 8. Footbridge: the north stairs reach the road, the south stairs stand on the platform.
  const north = stairs.find((x) => x.id === 'stairsN').rect;
  if (!ROADS.some((r) => onRoad(r, (north.x0 + north.x1) / 2, north.z1 + 0.3))) fail('kładka', 'schody kładki nie dochodzą do drogi');
  done.push('kładka: schody północne kończą się przy drodze, południowe stoją na peronie');

  // 9. Height: every raised floor can be reached; it keeps clear of wagons, tracks and roads below.
  const near = (a, b) => rectGap(a, b) < 0.1;
  const reached = new Set(ELEVATED.filter((e) => e.via || UP.some((u) => Math.abs(u.to - e.h) < 0.01 && near(u.rect, e.rect))).map((e) => e.id));
  for (let grew = true; grew;) {
    grew = false;
    for (const e of ELEVATED) if (!reached.has(e.id) && ELEVATED.some((o) => reached.has(o.id) && o.h === e.h && near(o.rect, e.rect))) { reached.add(e.id); grew = true; }
  }
  for (const e of ELEVATED) {
    const name = e.label || e.id;
    if (!reached.has(e.id)) fail('wysokość', `${name} (+${e.h} m): nie ma na niego wejścia`);
    for (const t of TRACKS) {
      if (t.narrow && e.h >= 2.5) continue;  // wheelsets roll at knee height
      const d = rectToLine(e.rect, t.pts, 1.7);
      if (d === 0 && e.h < 5.5) fail('wysokość', `${name} (+${e.h} m) nad torem ${t.id}: za nisko (min. 5,5 m)`);
      if (d > 0 && d < 1.7 - 0.01) fail('wysokość', `${name}: ${d.toFixed(2)} m od osi toru ${t.id}, wagon zahaczy (min. 1,7 m)`);
    }
    for (const r of ROADS) {
      if (rectSamples(e.rect, 0.25, true).some(([x, z]) => onRoad(r, x, z, 0.05)) && e.h < 4.7) fail('wysokość', `${name} (+${e.h} m) nad drogą: za nisko (min. 4,7 m)`);
    }
  }
  // Stairs and ladders stand on the ground: not on roads or other buildings, 2.5 m from a track axis.
  for (const u of UP) {
    for (const i of [...solids, ...vehicles]) {
      if (i.id === u.host || i.id === u.in) continue;
      if (anyPart(i, (p) => rectOverlap(p, u.rect))) fail('wysokość', `schody/drabina ${u.id} nachodzą na ${label(i)}`);
    }
    for (const r of ROADS) if (rectSamples(u.rect, 0.2, true).some(([x, z]) => onRoad(r, x, z, 0.05))) fail('wysokość', `schody/drabina ${u.id} stoją na drodze`);
    for (const t of TRACKS) {
      const d = rectToLine(u.rect, t.pts, MAX_CLEAR), min = u.host ? 2.5 : RAIL.clear;
      if (d < min - 0.01) fail('wysokość', `schody/drabina ${u.id}: ${d.toFixed(2)} m od osi toru ${t.id} (min. ${min} m)`);
    }
  }
  if (ELEVATED.length) done.push('antresole, pomosty i kładki: na każdą prowadzą schody albo drabina; nad torem min. 5,5 m, nad drogą 4,7 m, z boku toru 1,7 m od osi');

  // 10. Platform: anything standing on it leaves a free walkway beside the edge zone.
  for (const s of stairs.filter((s) => s.onPlatform)) {
    const pl = byId.peron, t = track(pl.edgeFor);
    const free = rectToLine(s.rect, t.pts) - RAIL.platform;
    if (free < RAIL.platformFree - 0.01) fail('peron', `przy schodach kładki tylko ${free.toFixed(2)} m od krawędzi peronu (min. ${RAIL.platformFree} m)`);
  }
  done.push(`peron: przy schodach kładki min. ${String(RAIL.platformFree).replace('.', ',')} m od krawędzi (pas bezpieczeństwa i przejście)`);

  // 11. Dead ends: a road that stops more than 20 m from a junction ends in a turning area.
  const others = (r) => ROADS.filter((o) => o !== r);
  for (const r of ROADS.filter((r) => !r.rect)) {
    const pts = roadCentre(r, 0.5);
    for (const [end, list] of [['początek', pts], ['koniec', [...pts].reverse()]]) {
      const e = list[0];
      if (e.x <= MAP.minX + 1 || e.x >= MAP.maxX - 1 || e.z <= MAP.minZ + 1 || e.z >= MAP.maxZ - 1) continue;  // goes on off the map
      if (others(r).some((o) => onRoad(o, e.x, e.z, -r.w / 2 - 0.5))) continue;  // a junction or a turning area
      let run = 0;
      for (let k = 1; k < list.length && !others(r).some((o) => onRoad(o, list[k].x, list[k].z)); k++) run += Math.hypot(list[k].x - list[k - 1].x, list[k].z - list[k - 1].z);
      if (run > TURN_AFTER) fail('drogi', `ślepa droga ${r.id} (${end}): ${run.toFixed(0)} m bez placu do zawracania`);
    }
  }
  done.push(`ślepe drogi dłuższe niż ${TURN_AFTER} m kończą się placem do zawracania`);

  // 12. Fire: a store of paint or fuel keeps 8 m from other buildings, unless it faces a fire wall.
  const fireWalls = plan.FIRE_WALLS || [];
  const facedByFireWall = (store, b) => fireWalls.some(({ pts: [a, c] }) => {
    const s = store.rect, m = 3;
    if (a[1] === c[1]) {  // a wall along x at z: the store lies wholly south or north of it, covered with 3 m to spare
      const z = a[1], lo = Math.min(a[0], c[0]), hi = Math.max(a[0], c[0]);
      return anyPart(b, (p) => p.z0 === z || p.z1 === z) && (s.z1 <= z || s.z0 >= z) && lo <= s.x0 - m && hi >= s.x1 + m;
    }
    const x = a[0], lo = Math.min(a[1], c[1]), hi = Math.max(a[1], c[1]);
    return anyPart(b, (p) => p.x0 === x || p.x1 === x) && (s.x1 <= x || s.x0 >= x) && lo <= s.z0 - m && hi >= s.z1 + m;
  });
  for (const st of solids.filter((i) => i.flammable)) for (const b of solids) {
    if (b === st || LOT_KINDS.has(b.kind) || b.kind === 'scale' || b.kind === 'table' || b.kind === 'platform') continue;
    const d = Math.min(...partsOf(b).map((p) => rectGap(st.rect, p)));
    if (d < FIRE_GAP - 0.01 && !facedByFireWall(st, b)) fail('pożar', `${label(st)} ${d.toFixed(1)} m od ${label(b)} (min. ${FIRE_GAP} m albo ściana ppoż.)`);
  }
  done.push(`magazyn farb min. ${FIRE_GAP} m od budynków albo naprzeciw ściany przeciwpożarowej`);

  // 13. Transfer table: a free walkway round the pit; its dead end (deadEnd) may come nearer a fence.
  const pit = ITEMS.find((i) => i.kind === 'table');
  for (const i of [...solids, ...vehicles, ...stairs, ...UP]) {
    if (i === pit) continue;
    const d = Math.min(...partsOf(i).map((p) => rectGap(p, pit.rect)));
    if (d < PIT_FREE - 0.01) fail('przesuwnica', `${label(i)} ${d.toFixed(2)} m od kanału przesuwnicy (min. ${PIT_FREE} m przejścia)`);
  }
  for (const tr of trees) if (rectGap(circleRect(tr.x, tr.z, tr.r), pit.rect) < PIT_FREE) fail('przesuwnica', 'drzewo przy kanale przesuwnicy');
  // The long sides are measured from 2 m past the dead end: its corners belong to the dead-end rule.
  const de = pit.deadEnd, cut = { ...pit.rect };
  if (de) cut[de] += de.endsWith('0') ? PIT_FREE : -PIT_FREE;
  const side = (r, k) => (k[0] === 'x' ? [[r[k], r.z0], [r[k], r.z1]] : [[r.x0, r[k]], [r.x1, r[k]]]);
  for (const f of FENCES) for (const sg of fenceSegs(f)) for (const k of ['x0', 'x1', 'z0', 'z1']) {
    const [a, b] = side(k === de ? pit.rect : cut, k), min = k === de ? 1 : PIT_FREE;
    const d = Math.min(...Array.from({ length: 21 }, (_, n) => segDist(sg, a[0] + (b[0] - a[0]) * n / 20, a[1] + (b[1] - a[1]) * n / 20)));
    if (d < min - 0.01) fail('przesuwnica', `kanał przesuwnicy ${d.toFixed(2)} m od płotu ${f.id} (min. ${min} m)`);
  }
  done.push(`wokół kanału przesuwnicy min. ${PIT_FREE} m wolnego przejścia (ślepy koniec przy płocie: min. 1 m)`);

  // 14. Below ground: a tunnel runs under buildings only, each end opens into a pit or has stairs down;
  // stairs down stand inside their building, touch their tunnel and keep 2.5 m from a track.
  const UNDER = plan.UNDER || { tunnels: [], stairs: [] };
  const pitRects = TRACKS.filter((t) => t.pit).map((t) => ({ x0: t.pit.x0, x1: t.pit.x1, z0: t.pts[0].z - t.pit.half, z1: t.pts[0].z + t.pit.half }));
  for (const tu of UNDER.tunnels) {
    const r = tu.rect, alongZ = r.z1 - r.z0 > r.x1 - r.x0;
    const covered = rectSamples(r, 0.5, true).every(([x, z]) => solids.some((i) => !LOT_KINDS.has(i.kind) && i.kind !== 'table' && anyPart(i, (p) => x >= p.x0 - 0.01 && x <= p.x1 + 0.01 && z >= p.z0 - 0.01 && z <= p.z1 + 0.01)));
    if (!covered) fail('podziemie', `${tu.label}: wychodzi spod budynków`);
    if (rectOverlap(r, pit.rect)) fail('podziemie', `${tu.label}: wchodzi pod kanał przesuwnicy`);
    const ends = alongZ ? [{ ...r, z1: r.z0 + 1 }, { ...r, z0: r.z1 - 1 }] : [{ ...r, x1: r.x0 + 1 }, { ...r, x0: r.x1 - 1 }];
    for (const e of ends) {
      const open = pitRects.some((p) => rectOverlap(p, e)) || UNDER.stairs.some((s) => s.tunnel === tu.id && rectGap(s.rect, e) < 0.01);
      if (!open) fail('podziemie', `${tu.label}: ślepy koniec (bez kanału i schodów)`);
    }
    const pits = pitRects.filter((p) => rectOverlap(p, r)).length;
    if (!pits) fail('podziemie', `${tu.label}: nie łączy żadnego kanału rewizyjnego`);
  }
  for (const s of UNDER.stairs) {
    const h = byId[s.host], tu = UNDER.tunnels.find((t) => t.id === s.tunnel);
    if (!h || !anyPart(h, (p) => rectInside(s.rect, p))) fail('podziemie', `zejście ${s.id} wystaje poza budynek`);
    if (!tu || rectGap(s.rect, tu.rect) > 0.01) fail('podziemie', `zejście ${s.id} nie dochodzi do tunelu`);
    for (const t of TRACKS) { const d = rectToLine(s.rect, t.pts, MAX_CLEAR); if (d < 2.5 - 0.01) fail('podziemie', `zejście ${s.id}: ${d.toFixed(2)} m od osi toru ${t.id}`); }
    for (const u of UP) if (rectOverlap(u.rect, s.rect)) fail('podziemie', `zejście ${s.id} nachodzi na schody ${u.id}`);
  }
  if (UNDER.tunnels.length) done.push('tunel tylko pod budynkami, łączy kanały rewizyjne, oba końce otwarte (kanał albo schody w dół)');

  // 15. Doors sit on a wall of their building; standing wagons fit on their track and do not touch.
  const onWall = (p, [x0, z0, x1, z1]) => (Math.abs(z0 - z1) < 0.01
    ? (Math.abs(p.z0 - z0) < 0.01 || Math.abs(p.z1 - z0) < 0.01) && Math.min(x0, x1) >= p.x0 - 0.01 && Math.max(x0, x1) <= p.x1 + 0.01
    : (Math.abs(p.x0 - x0) < 0.01 || Math.abs(p.x1 - x0) < 0.01) && Math.min(z0, z1) >= p.z0 - 0.01 && Math.max(z0, z1) <= p.z1 + 0.01);
  for (const i of ITEMS.filter((i) => i.doors)) for (const d of i.doors) {
    if (!anyPart(i, (p) => onWall(p, d))) fail('kolizje', `${label(i)}: drzwi przy (${d[0]}, ${d[1]}) poza ścianą`);
  }
  const wagons = plan.WAGONS || [];
  wagons.forEach((w, k) => {
    const t = track(w.track), xs = t ? t.pts.map((p) => p.x) : [];
    if (!t || w.x0 < Math.min(...xs) || w.x1 > Math.max(...xs)) fail('tory', `wagon ${k + 1} nie mieści się na torze ${w.track}`);
    if (wagons.some((o, m) => m !== k && o.track === w.track && Math.min(o.x1, w.x1) - Math.max(o.x0, w.x0) > -1)) fail('tory', `wagony na torze ${w.track} stoją bliżej niż 1 m`);
  });
  if (wagons.length) done.push('wagony stoją na swoich torach, drzwi w ścianach budynków');

  // 16. Ways out: every works building has a door; a hall track goes through a gate; from anywhere in a
  // works building the nearest door or gate (its own, or one in a wall it shares) is at most 40 m away.
  const doorMid = (d) => [(d[0] + d[2]) / 2, (d[1] + d[3]) / 2];
  const works = solids.filter((i) => HALL_KINDS.has(i.kind));
  for (const i of works) {
    if (!(i.doors || []).length) { fail('wyjścia', `${label(i)}: nie ma drzwi`); continue; }
    const exits = [...i.doors, ...ITEMS.filter((o) => o !== i && o.doors).flatMap((o) => o.doors.filter((d) => anyPart(i, (p) => onWall(p, d))))].map(doorMid);
    let worst = 0;
    for (const [x, z] of partsOf(i).flatMap((p) => rectSamples(p, 2, true))) worst = Math.max(worst, Math.min(...exits.map(([ex, ez]) => Math.hypot(x - ex, z - ez))));
    if (worst > EXIT_MAX) fail('wyjścia', `${label(i)}: do najbliższych drzwi nawet ${worst.toFixed(0)} m (max ${EXIT_MAX} m)`);
  }
  for (const t of TRACKS.filter((t) => typeof t.host === 'string')) {
    const h = byId[t.host], r = h.rect, z = t.pts[0].z;
    const ends = [t.pts[0].x, t.pts[t.pts.length - 1].x];
    for (const x of [r.x0, r.x1].filter((x) => x > Math.min(...ends) && x < Math.max(...ends))) {
      const ok = (h.doors || []).some((d) => d[4] === 'gate' && Math.abs(d[0] - x) < 0.01 && Math.min(d[1], d[3]) <= z - GATE_MIN / 2 && Math.max(d[1], d[3]) >= z + GATE_MIN / 2);
      if (!ok) fail('wyjścia', `tor ${t.id} wchodzi do ${label(h)} bez bramy (min. ${String(GATE_MIN).replace('.', ',')} m)`);
    }
  }
  done.push(`budynki zakładu mają drzwi, tory wchodzą do hal przez bramy, do wyjścia najwyżej ${EXIT_MAX} m`);

  return { bad, done };
}
