// The works hall seen from outside (#308): the high brick nave with its gable roof and two track gates, the wing with the
// sawtooth roof (grey silicate brick) and the narrow annex along the east side. Walls have door gaps and one collider
// per piece; what is inside is in worksInside.js (drawn only when you are near).
import * as THREE from 'three';
import { mat } from './kit.js';
import { wall, prism, slab, glassRow, WALL as T } from './worksKit.js';
import { PLACES as P, TRACKS as TR, BUILD_COLORS as C } from '../../data/depot2.js';

const H = P.hall, N = H.nave, S = H.saw, A = H.annex;
const GATE = { w: 2.25, top: 5.2 };

/** Where the doors are (shared with the interior): gaps in walls, by z (side walls) or x (south/north walls). */
export const DOORS = {
  gates: TR.hallTrackX,                                           // nave south wall, at the tracks
  naveToWing: [{ a: 108, b: 110, top: 2.6 }, { a: 130, b: 134, top: 3.6 }, { a: 145, b: 147, top: 2.6 }],   // nave east wall: tool room, machine shop, electrical shop
  wingSouth: [{ a: -72.5, b: -70.5, top: 2.5 }],                  // from the yard into the tool room
  wingNorth: [{ a: -66, b: -64, top: 2.5 }],                      // the back door of the electrical shop
  wingToAnnex: [{ a: 110, b: 111.3, top: 2.4 }, { a: 122, b: 123.3, top: 2.4 }, { a: 134, b: 135.4, top: 2.4 }, { a: 146, b: 147.3, top: 2.4 }],  // both walls of the strip between wing and annex
  annexEast: [{ a: 109, b: 111, top: 2.5 }, { a: 146.5, b: 149, top: 2.8 }],   // staff room and store, from the yard
  wingPart: [[{ a: -70, b: -68.8, top: 2.4 }], [{ a: -75, b: -73.6, top: 2.4 }], [{ a: -62, b: -60.8, top: 2.4 }]],   // x of the door in each wing wall (H.wingWallsZ)
  annexPart: [{ a: -54.2, b: -53.0, top: 2.4 }],                    // same door in both annex walls (H.annexWallsZ)
};

function stencilPlate(text, w, h) {
  const c = document.createElement('canvas');
  c.width = 256; c.height = 40;
  const g = c.getContext('2d');
  g.fillStyle = '#a8a497'; g.fillRect(0, 0, 256, 40);
  g.fillStyle = '#2b2d27'; g.font = 'bold 26px monospace'; g.textAlign = 'center'; g.textBaseline = 'middle';
  g.fillText(text, 128, 22);
  g.fillStyle = 'rgba(90,58,38,0.35)'; g.fillRect(0, 30, 256, 10);   // rust streaks
  const t = new THREE.CanvasTexture(c);
  t.magFilter = THREE.NearestFilter; t.minFilter = THREE.NearestFilter;
  const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshLambertMaterial({ map: t }));
  m.userData.noMerge = true;
  return m;
}

export function buildHallOutside(zone) {
  const mid = (N.x0 + N.x1) / 2;
  // ---- the nave: red brick on a concrete plinth, darker pilasters every 5 m ----
  wall(zone, 'z', N.z0, N.z1, N.x0, N.x0 + T, N.h, C.brick);                                          // west
  wall(zone, 'x', N.x0, N.x1, N.z1 - T, N.z1, N.h, C.brick);                                          // north
  wall(zone, 'x', N.x0, N.x1, N.z0, N.z0 + T, N.h, C.brick, TR.hallTrackX.map((x) => ({ a: x - GATE.w, b: x + GATE.w, top: GATE.top })));   // south, with the two gates
  wall(zone, 'z', N.z0, N.z1, N.x1 - T, N.x1, N.h, C.brick, DOORS.naveToWing);                         // east (doors into the wing)
  wall(zone, 'z', N.z0, N.z1, N.x0 - 0.1, N.x0, 0.7, C.concrete, [], false);                          // plinths
  wall(zone, 'x', N.x0, N.x1, N.z1, N.z1 + 0.1, 0.7, C.concrete, [], false);
  wall(zone, 'x', N.x0, N.x1, N.z0 - 0.1, N.z0, 0.7, C.concrete, TR.hallTrackX.map((x) => ({ a: x - GATE.w, b: x + GATE.w, top: 0.7 })), false);
  for (let z = N.z0 + 2; z < N.z1; z += 5) zone.box(N.x0 - 0.25, N.x0, 0, N.h, z - 0.3, z + 0.3, C.brickDark, false);   // outside pilasters (inside ones in worksInside)
  // windows under the roof: the west wall (both faces), above the gates and on the north wall
  glassRow(zone, 'z', N.x0, N.z0 + 3, N.z1 - 2, 6.0, 8.0, 1.6, 3.4);
  glassRow(zone, 'z', N.x0 + T, N.z0 + 3, N.z1 - 2, 6.0, 8.0, 1.6, 3.4);
  for (const x of TR.hallTrackX) for (const f of [N.z0, N.z0 + T]) glassRow(zone, 'x', f, x - 2.0, x + 2.0, 6.2, 8.2, 1.8, 0.4);
  for (const f of [N.z1 - T, N.z1]) glassRow(zone, 'x', f, N.x0 + 2, N.x1 - 2, 6.0, 8.0, 1.8, 2.2);
  // gate frames, a sliding leaf pushed half open on the outside, its rail
  for (const x of TR.hallTrackX) {
    for (const s of [-1, 1]) zone.box(x + s * GATE.w - (s > 0 ? 0 : 0.3), x + s * GATE.w + (s > 0 ? 0.3 : 0), 0, GATE.top, N.z0 - 0.2, N.z0 + T + 0.1, C.concrete, false);
    zone.box(x - GATE.w - 0.3, x + GATE.w + 0.3, GATE.top, GATE.top + 0.3, N.z0 - 0.2, N.z0 + T + 0.1, C.concrete, false);
    zone.box(x + GATE.w, x + GATE.w + 2.3, 0.1, GATE.top - 0.1, N.z0 - 0.3, N.z0 - 0.15, C.wood, false);                  // the open leaf (planks)
    zone.box(x + GATE.w, x + GATE.w + 2.3, 2.4, 2.55, N.z0 - 0.32, N.z0 - 0.15, C.steel, false, false);                  // a steel strap
    zone.box(x - GATE.w, x + GATE.w + 2.3, GATE.top + 0.3, GATE.top + 0.45, N.z0 - 0.4, N.z0 - 0.25, C.steel, false, false); // the leaf's rail
  }
  const plate = stencilPlate('ЦЕХ №3 · РЕМОНТ', 2.3, 0.36);
  plate.position.set((TR.hallTrackX[0] + TR.hallTrackX[1]) / 2, 6.9, N.z0 - 0.02);
  plate.rotation.y = Math.PI;   // faces south, into the yard
  zone.group.add(plate);
  // gable roof over the nave; triangles close the two ends
  slab(zone, N.x0 - 0.5, N.h - 0.2, mid, N.ridge, N.z0 - 0.5, N.z1 + 0.3, C.tar);
  slab(zone, mid, N.ridge, N.x1 + 0.5, N.h - 0.2, N.z0 - 0.5, N.z1 + 0.3, C.tar);
  zone.box(mid - 0.2, mid + 0.2, N.ridge - 0.05, N.ridge + 0.2, N.z0 - 0.5, N.z1 + 0.3, C.steel, false, false);        // ridge cap
  for (const [z0, z1] of [[N.z0, N.z0 + T], [N.z1 - T, N.z1]]) prism(zone, [[N.x0, N.h], [N.x1, N.h], [mid, N.ridge - 0.1]], z0, z1, C.brick);

  // ---- the sawtooth wing: grey silicate brick, four teeth (a slanted roof, a glazed face) ----
  wall(zone, 'x', S.x0, S.x1, S.z0, S.z0 + T, S.h, C.hutGrey, DOORS.wingSouth);
  wall(zone, 'x', S.x0, S.x1, S.z1 - T, S.z1, S.h, C.hutGrey, DOORS.wingNorth);
  wall(zone, 'z', S.z0, S.z1, S.x1 - T, S.x1, S.h, C.hutGrey, DOORS.wingToAnnex);                       // its east wall, toward the annex
  wall(zone, 'x', S.x0, S.x1, S.z0 - 0.1, S.z0, 0.7, C.concrete, DOORS.wingSouth.map((d) => ({ ...d, top: 0.7 })), false);
  wall(zone, 'x', S.x0, S.x1, S.z1, S.z1 + 0.1, 0.7, C.concrete, [], false);
  glassRow(zone, 'x', S.z0, S.x0 + 1.5, -73.4, 2.0, 3.6, 1.4, 1.2);
  glassRow(zone, 'x', S.z0, -69.6, S.x1 - 1.2, 2.0, 3.6, 1.4, 1.2);
  glassRow(zone, 'x', S.z1, S.x0 + 1.5, S.x1 - 1.2, 2.0, 3.6, 1.4, 1.2);
  const tooth = (S.x1 - S.x0) / 4;
  for (let i = 0; i < 4; i++) {
    const xa = S.x0 + i * tooth, xb = xa + tooth;
    slab(zone, xa, S.h + 0.1, xb, S.h + 2.4, S.z0 - 0.2, S.z1 + 0.2, C.tar);
    zone.box(xb - 0.1, xb, S.h + 0.1, S.h + 2.4, S.z0, S.z1, C.glass, false, false);                    // the glazed face, looking over the lower tooth
    for (const [z0, z1] of [[S.z0, S.z0 + T], [S.z1 - T, S.z1]]) prism(zone, [[xa, S.h], [xb, S.h], [xb, S.h + 2.4], [xa, S.h + 0.1]], z0, z1, C.hutGrey);
  }
  zone.box(-71.2, -69.8, 3.0, 10.8, 121.3, 122.7, C.brickDark, false);                                    // the forge's chimney, up through the roof

  // ---- the annex: a flat roof strip, doors toward the yard ----
  wall(zone, 'x', A.x0, A.x1, A.z0, A.z0 + T, A.h, C.hutGrey);
  wall(zone, 'x', A.x0, A.x1, A.z1 - T, A.z1, A.h, C.hutGrey);
  wall(zone, 'z', A.z0, A.z1, A.x1 - T, A.x1, A.h, C.hutGrey, DOORS.annexEast);
  wall(zone, 'z', A.z0, A.z1, A.x0, A.x0 + T, A.h, C.hutGrey, DOORS.wingToAnnex);
  wall(zone, 'z', A.z0, A.z1, A.x1, A.x1 + 0.1, 0.7, C.concrete, DOORS.annexEast.map((d) => ({ ...d, top: 0.7 })), false);
  zone.box(A.x0 - 0.2, A.x1 + 0.4, A.h, A.h + 0.3, A.z0 - 0.3, A.z1 + 0.3, C.tar);
  for (const z of [112, 125, 140]) glassRow(zone, 'z', A.x1, z, z + 1.4, 2.0, 3.2, 1.4, 1);
  // a door ajar (plank leaf) at the tool-room door and the staff-room door
  const leaf = (x, y, z, ry) => { const m = zone.box(-0.45, 0.45, 0, 2.1, -0.03, 0.03, C.wood, false, false); m.position.set(x, y + 1.05, z); m.rotation.y = ry; };
  leaf(-72.34, 0, S.z0 - 0.42, 1.2);
  leaf(A.x1 + 0.42, 0, 108.85, 0.35);
}
