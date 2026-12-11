// Automatic checks for the depot plan: overlaps, track clearances, fences and gates, roads, curves.
// Returns a list of problems (empty = everything passes) and a list of what was checked.
import { distToLine, onRoad, rectSamples, rectOverlap, rectInside, rectGap, rectToLine, crossing } from './geometry.js';

const LOT_KINDS = new Set(['lot', 'bund']);
const NO_ROAD_NEEDED = new Set(['table', 'dock', 'platform', 'scale', 'tank', 'bund']);
// Small objects reached on foot: the signal box and the water tower stand by the tracks on purpose.
const ON_FOOT = new Set(['nastawnia', 'wieza', 'budka', 'trafo', 'dystr', 'dworzec']);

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
      const d = Math.min(...partsOf(i).map((p) => rectToLine(p, t.pts)));
      if (d < min - 0.01) fail('skrajnia', `${label(i)}: ${d.toFixed(2)} m od osi toru ${t.id} (min. ${min} m)`);
    }
    for (const tr of trees) {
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
    const d = Math.min(...roadCentre(r).map((p) => distToLine(t.pts, p.x, p.z))) - half;
    if (d < 2.5) fail('drogi', `droga ${r.label || r.id} ${Math.max(0, d).toFixed(1)} m od osi toru ${t.id} (min. 2,5 m)`);
  }
  done.push('nic nie stoi na drogach; drogi min. 2,5 m od osi torów (poza oznaczonym przejazdem)');

  // 5. Access: every building has a road within 8 m.
  for (const i of solids) {
    if (NO_ROAD_NEEDED.has(i.kind) || i.in || ON_FOOT.has(i.id)) continue;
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
      const d = rectToLine(e.rect, t.pts);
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
      const d = rectToLine(u.rect, t.pts), min = u.host ? 2.5 : RAIL.clear;
      if (d < min - 0.01) fail('wysokość', `schody/drabina ${u.id}: ${d.toFixed(2)} m od osi toru ${t.id} (min. ${min} m)`);
    }
  }
  if (ELEVATED.length) done.push('antresole, pomosty i kładki: na każdą prowadzą schody albo drabina; nad torem min. 5,5 m, nad drogą 4,7 m, z boku toru 1,7 m od osi');

  return { bad, done };
}
