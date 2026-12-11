// Depot 6 grey-box shells (#376): walls with door gaps, roofs, props and the hall cells, grouped in zones.
// Reuses depot2's kit (createZone, wall(), bakeBig). No lights. Every wall, tank, chimney, dock and container
// is a THREE.Box3 in `colliders`; roofs have none.
import { createZone, unitBox } from '../depot2/kit.js';
import { bakeBig } from '../depot2/parts.js';
import { ITEMS, TANKS, CHIMNEYS } from '../../data/depot6/buildings.js';
import * as S from '../../data/depot6/shells.js';
import { rectsOf, layout, makeDoors, emitWalls } from './walls6.js';
import { roofFor } from './roofs6.js';
import { propFor, patch, tanks, chimney } from './props6.js';
import { buildCells, updateCells } from './cells6.js';

const WALL_KINDS = ['old', 'oldObj', 'new', 'hall'];
const isMember = (m, id) => m === id || (m.endsWith('*') && id.startsWith(m.slice(0, -1)));

/** Bounding box of a zone's members (+ pad), from item rects, tanks and chimneys. */
function zoneRect(members) {
  const boxes = [];
  for (const m of members) {
    if (m === 'TANKS') TANKS.forEach(([x, z, r]) => boxes.push({ x0: x - r, x1: x + r, z0: z - r, z1: z + r }));
    else if (m.startsWith('chimney:')) { const [x, z, r] = CHIMNEYS[m.endsWith('boiler') ? 0 : 1]; boxes.push({ x0: x - r, x1: x + r, z0: z - r, z1: z + r }); }
    else ITEMS.filter((it) => isMember(m, it.id)).forEach((it) => boxes.push(it.rect));
  }
  const p = S.ZONE_PAD;
  return {
    x0: Math.min(...boxes.map((b) => b.x0)) - p, x1: Math.max(...boxes.map((b) => b.x1)) + p,
    z0: Math.min(...boxes.map((b) => b.z0)) - p, z1: Math.max(...boxes.map((b) => b.z1)) + p,
  };
}

export function buildShells({ scene, colliders }) {
  const t0 = performance.now();
  const zones = Object.fromEntries(Object.entries(S.ZONES).map(([name, members]) => [name, createZone(name, zoneRect(members), colliders)]));
  const zoneOf = (id) => {
    const hit = Object.entries(S.ZONES).filter(([, ms]) => ms.some((m) => isMember(m, id))).map(([n]) => n);
    if (hit.length !== 1) console.error(`depot6 shells: item ${id} is in ${hit.length} zones`);   // must be exactly one
    return zones[hit[0]];
  };
  const items = ITEMS.filter((it) => !S.SKIP.includes(it.id));
  const zoneCache = new Map(items.map((it) => [it.id, zoneOf(it.id)]));
  const zoneFor = (r) => zoneCache.get(r.id);

  // 1. walls, roofs and doors of the buildings
  const buildings = items.filter((it) => WALL_KINDS.includes(it.kind) && !S.PROPS.includes(it.id));
  const rects = buildings.flatMap(rectsOf);
  const segs = layout(rects);
  const { doors, chosen } = makeDoors(buildings, segs);
  emitWalls(segs, doors, zoneFor);
  for (const r of rects) roofFor(zoneFor(r), r);

  // 2. patches, docks, bund, tanks, shelters...
  for (const it of items) {
    const zone = zoneCache.get(it.id);
    if (S.PROPS.includes(it.id)) propFor(zone, it);
    if (S.PATCH_KINDS.includes(it.kind) || S.PATCH_COLOR[it.id]) patch(zone, it.rect, S.PATCH_COLOR[it.id] ?? 'dirt');
  }
  tanks(zones.tanks);
  chimney(zones.strip, 0);
  chimney(zones.foundry, 1);

  // 3. hall cell interiors (own groups, switched by update())
  const rectsById = {};
  for (const r of rects) (rectsById[r.id] ??= []).push(r);
  const cells = buildCells(rectsById, doors, colliders);

  // 4. bake: few big meshes per zone and material
  const zoneList = Object.values(zones);
  for (const z of zoneList) { bakeBig(z, S.BAKE_CELL); scene.add(z.group); }
  for (const c of cells) { c.interior.visible = false; scene.add(c.interior); }

  const groups = [...zoneList.map((z) => z.group), ...cells.map((c) => c.interior)];
  return {
    zones: zoneList,
    cells,
    update(px, pz) { updateCells(cells, px, pz); },
    dispose() {
      const mats = new Set();
      for (const g of groups) {
        g.removeFromParent();
        g.traverse((o) => {
          if (o.geometry && o.geometry !== unitBox) o.geometry.dispose();   // the unit box is shared map-wide
          if (o.material) mats.add(o.material);
        });
      }
      mats.forEach((m) => m.dispose());   // shared materials are rebuilt on next use
    },
    // for tests and the report
    info: { doors, chosenDoors: chosen, buildMs: performance.now() - t0 },
  };
}
