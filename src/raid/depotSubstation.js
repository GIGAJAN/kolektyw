// The transformer substation (stacja transformatorowa, "TP"): a squat red-brick hut in the goods yard, south of the
// office, east of the guards' lane at x = 46. A heavy green steel door (F, doors.js) with a warning sign opens on a real
// room: a concrete floor, the transformer (green box, three insulators), a lamp, and on the north wall the control
// cabinet with the alarm wires (depotSubstationPanel.js). On the roof: three insulators and a pipe stub; a cable
// goes up and straight north to a box on the office's south wall (straight runs, right angles only).
// Built directly in world coordinates (the hut itself in its own group). No real light: the lamp is a glowing bulb
// and an additive pool. Guards never go in (a nav box) and cannot see through it (a sight box).
import * as THREE from 'three';
import { OFFICE } from '../data/depotOffice.js';
import { SUBSTATION as SUB } from '../data/officeAlarm.js';
import { makeDoor } from './doors.js';
import { COL, mat, slab, put, cylinder, canvasTex, tiledBox } from './depotOfficeParts.js';
import { buildPanel } from './depotSubstationPanel.js';
import { wireNoteTexture } from './officeWireNote.js';

const BRICK = 0x8a4a35, DOOR = 0x3f5a4a, TRAFO = 0x4a4f3f, BLACK = 0x1e1d1b;

let brickMat = null;
const redBrick = () => (brickMat ??= mat(0xffffff, {
  map: canvasTex(64, 32, (g) => {
    g.fillStyle = '#5f5d56'; g.fillRect(0, 0, 64, 32);
    const shades = ['#8a4a35', '#7e4330', '#94543c', '#86472f'];
    for (let row = 0; row < 4; row++) {
      const off = row % 2 ? 16 : 0;
      for (let i = -1; i < 3; i++) { g.fillStyle = shades[(row * 3 + i + 4) % shades.length]; g.fillRect(off + i * 32 + 1, row * 8 + 1, 30, 6); }
    }
  }, { repeat: true }),
}));

const signTex = () => canvasTex(96, 128, (g) => {
  g.fillStyle = '#b39a4a'; g.fillRect(0, 0, 96, 128);
  g.strokeStyle = '#1e1d1b'; g.lineWidth = 4; g.strokeRect(3, 3, 90, 122);
  g.fillStyle = '#1e1d1b'; g.font = 'bold 14px monospace'; g.textAlign = 'center'; g.textBaseline = 'middle';
  g.fillText('ОПАСНО!', 48, 19);
  g.beginPath();   // a lightning bolt
  for (const [x, y] of [[56, 32], [28, 72], [46, 72], [36, 104], [68, 58], [50, 58], [64, 32]]) g.lineTo(x, y);
  g.fill();
  g.fillText('10 кВ', 48, 117);
  g.fillStyle = 'rgba(90,58,38,0.5)'; g.fillRect(0, 100, 20, 28); g.fillRect(70, 0, 26, 12);    // rust
});

// at / cable: the new depot (#314) stands it elsewhere and has no office wall next to it for the cable to run to.
export function createSubstation({ camera, scene, isPlaying, onCut, at = SUB.at, cable = true }) {
  const { x: cx, z: cz } = at;
  const hx = SUB.size.x / 2, hz = SUB.size.z / 2, t = SUB.wall, H = SUB.height;
  const root = new THREE.Group();
  const hut = new THREE.Group();
  hut.position.set(cx, 0, cz);
  hut.userData.acoustic = 'brick';
  root.add(hut);
  const solids = [];   // world-space colliders
  const solid = (x0, x1, y0, y1, z0, z1) => solids.push(new THREE.Box3(new THREE.Vector3(cx + x0, y0, cz + z0), new THREE.Vector3(cx + x1, y1, cz + z1)));
  const brick = (x0, x1, y0, y1, z0, z1, collide = true) => {
    const m = new THREE.Mesh(tiledBox(x0, x1, y0, y1, z0, z1), redBrick());
    m.position.set((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2);
    hut.add(m);
    if (collide) solid(x0, x1, y0, y1, z0, z1);
  };
  const dw = SUB.doorW / 2;

  // ---- walls (the door is in the west wall), plinth, floor, roof ----
  brick(-hx, -hx + t, 0, H, -hz, -dw);                  // west wall, south of the door
  brick(-hx, -hx + t, 0, H, dw, hz);                    // ... and north of it
  brick(-hx, -hx + t, SUB.doorH, H, -dw, dw, false);    // the lintel over the door
  brick(hx - t, hx, 0, H, -hz + t, hz - t);             // east
  brick(-hx, hx, 0, H, hz - t, hz);                     // north
  brick(-hx, hx, 0, H, -hz, -hz + t);                   // south
  for (const [x0, x1, z0, z1] of [[-hx - 0.05, -hx, -hz - 0.05, -dw], [-hx - 0.05, -hx, dw, hz + 0.05], [hx, hx + 0.05, -hz - 0.05, hz + 0.05], [-hx, hx, hz, hz + 0.05], [-hx, hx, -hz - 0.05, -hz]]) {
    slab(hut, COL.concrete, x0, x1, 0, 0.35, z0, z1);   // a concrete plinth round the foot
  }
  slab(hut, COL.concreteDark, -hx - 0.3, -hx, 0, 0.1, -dw, dw);   // the doorstep
  slab(hut, COL.concrete, -hx + t, hx - t, 0, 0.04, -hz + t, hz - t);   // the floor
  slab(hut, COL.mortar, -hx + t, hx - t, H - 0.03, H, -hz + t, hz - t); // the ceiling, dark
  slab(hut, COL.tar, -hx - 0.15, hx + 0.15, H, H + 0.2, -hz - 0.15, hz + 0.15);   // the flat tar-paper roof
  slab(hut, COL.concrete, -hx - 0.15, hx + 0.15, H + 0.2, H + 0.26, -hz - 0.15, -hz - 0.09);   // a thin concrete lip on the edge
  slab(hut, COL.concrete, -hx - 0.15, hx + 0.15, H + 0.2, H + 0.26, hz + 0.09, hz + 0.15);
  slab(hut, COL.concrete, -hx - 0.15, -hx - 0.09, H + 0.2, H + 0.26, -hz - 0.09, hz + 0.09);
  slab(hut, COL.concrete, hx + 0.09, hx + 0.15, H + 0.2, H + 0.26, -hz - 0.09, hz + 0.09);
  solid(-hx - 0.15, hx + 0.15, H, H + 0.26, -hz - 0.15, hz + 0.15);

  // ---- on the roof: three insulators on the transformer's line and a pipe stub ----
  const TX = 0.8;                                        // the transformer's x, and the insulators'
  const ZS = [-1.2, -0.8, -0.4];
  for (const z of ZS) {
    slab(hut, COL.steel, TX - 0.14, TX + 0.14, H + 0.2, H + 0.25, z - 0.14, z + 0.14);
    cylinder(hut, COL.cream, 0.05, 0.07, 0.5, TX, H + 0.5, z, 8);
    for (const dy of [0.35, 0.5, 0.65]) cylinder(hut, COL.cream, 0.13, 0.13, 0.03, TX, H + dy, z, 8);
    cylinder(hut, COL.steel, 0.06, 0.06, 0.05, TX, H + 0.78, z, 8);
  }
  cylinder(hut, COL.steel, 0.09, 0.09, 0.9, -1.0, H + 0.65, 1.2, 8);                    // the pipe stub with a rain cap
  cylinder(hut, COL.steel, 0.16, 0.05, 0.1, -1.0, H + 1.15, 1.2, 8);
  slab(hut, COL.steel, -1.14, -0.86, H + 0.2, H + 0.26, 1.06, 1.34);

  // ---- the cable: up from the middle insulator, straight north to a box on the office's south wall, down into it ----
  // (the hut stands south of the office; straight runs only: up, north, down)
  if (cable) {
    const wallZ = OFFICE.at.z - OFFICE.W / 2 - 0.04 - 0.15, topY = H + 0.2 + 0.58 + 0.05, zs = cz + ZS[1];
    const dark = mat(BLACK), th = 0.07;
    const startX = cx + TX;
    const rod = (x0, x1, y0, y1, z0, z1) => slab(root, dark, x0, x1, y0, y1, z0, z1);
    rod(startX - th / 2, startX + th / 2, topY, SUB.cableY + th / 2, zs - th / 2, zs + th / 2);            // 1: straight up
    rod(startX - th / 2, startX + th / 2, SUB.cableY - th / 2, SUB.cableY + th / 2, zs - th / 2, wallZ + th / 2);   // 2: straight north
    rod(startX - th / 2, startX + th / 2, 3.95, SUB.cableY + th / 2, wallZ - th / 2, wallZ + th / 2);      // 3: straight down into the box
    for (const z of [zs, wallZ]) {
      const ball = new THREE.Mesh(new THREE.SphereGeometry(th * 0.75, 6, 5), dark);   // hides the gap at each corner
      ball.position.set(startX, SUB.cableY, z);
      root.add(ball);
    }
    slab(root, COL.guardGreen, startX - 0.17, startX + 0.17, 3.65, 3.95, wallZ - 0.15, wallZ + 0.15);      // the junction box on the office wall
    slab(root, COL.concreteDark, startX - 0.19, startX + 0.19, 3.95, 3.99, wallZ - 0.17, wallZ + 0.17);
  }

  // ---- inside: the transformer ----
  slab(hut, COL.concreteDark, 0.2, 1.35, 0, 0.12, -1.5, -0.1);                        // its plinth
  slab(hut, TRAFO, 0.3, 1.3, 0.12, 1.4, -1.45, -0.15);                                // the body
  for (let z = -1.35; z < -0.2; z += 0.15) slab(hut, 0x41463a, 0.27, 0.3, 0.25, 1.3, z, z + 0.06);   // cooling ribs on its west face
  slab(hut, TRAFO, 0.25, 1.35, 1.4, 1.46, -1.5, -0.1);                                // the lid
  for (const z of ZS) {
    cylinder(hut, COL.cream, 0.05, 0.09, 0.4, TX, 1.66, z, 8);                          // the three insulators
    for (const dy of [1.55, 1.7]) cylinder(hut, COL.cream, 0.12, 0.12, 0.03, TX, dy, z, 8);
    slab(hut, BLACK, TX - 0.02, TX + 0.02, 1.86, H - 0.03, z - 0.02, z + 0.02);        // ... up through the ceiling
  }
  slab(hut, COL.yellow, 0.255, 0.27, 0.8, 1.1, -0.95, -0.65);                          // a faded rating plate
  solid(0.2, 1.35, 0, 1.46, -1.5, -0.1);

  // ---- inside: the lamp (a fake: glowing bulb, halo, pool of warm light on the floor) ----
  const bulbMat = new THREE.MeshBasicMaterial({ color: 0xffd98a });
  const lampLive = new THREE.Group();
  lampLive.userData.noMerge = true;
  hut.add(lampLive);
  slab(lampLive, COL.steel, -0.3, -0.1, H - 0.18, H - 0.03, -0.1, 0.1);              // a wire cage
  const bulb = new THREE.Mesh(new THREE.BoxGeometry(0.1, 0.12, 0.1), bulbMat);
  bulb.position.set(-0.2, H - 0.22, 0);
  lampLive.add(bulb);
  const glowTex = canvasTex(64, 64, (g) => {
    const grad = g.createRadialGradient(32, 32, 1, 32, 32, 31);
    grad.addColorStop(0, 'rgba(255,255,255,1)'); grad.addColorStop(0.45, 'rgba(255,255,255,0.4)'); grad.addColorStop(1, 'rgba(255,255,255,0)');
    g.fillStyle = grad; g.fillRect(0, 0, 64, 64);
  });
  const halo = new THREE.Sprite(new THREE.SpriteMaterial({ map: glowTex, color: 0xffd98a, transparent: true, opacity: 0.8, blending: THREE.AdditiveBlending, depthWrite: false }));
  halo.scale.setScalar(0.9);
  halo.position.set(-0.2, H - 0.3, 0);
  lampLive.add(halo);
  const poolMat = new THREE.MeshBasicMaterial({ map: glowTex, color: 0xffd98a, transparent: true, opacity: 0.3, blending: THREE.AdditiveBlending, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2 });
  const pool = new THREE.Mesh(new THREE.PlaneGeometry(3.4, 3.4), poolMat);
  pool.rotation.x = -Math.PI / 2;
  pool.position.set(-0.1, 0.06, 0);
  lampLive.add(pool);
  let lampOut = false;
  const setLamp = (on) => {
    lampOut = !on;
    bulbMat.color.setHex(on ? 0xffd98a : 0x3a3428);
    halo.visible = pool.visible = on;
  };

  // ---- the wiring note pinned beside the cabinet ----
  const note = new THREE.Mesh(new THREE.PlaneGeometry(0.3, 0.2), new THREE.MeshLambertMaterial({ map: wireNoteTexture() }));
  note.rotation.y = Math.PI;
  note.position.set(-0.95, 1.5, hz - t - 0.01);
  note.userData.noMerge = true;
  hut.add(note);
  slab(hut, COL.paper, -1.0, -0.9, 1.62, 1.66, hz - t - 0.015, hz - t - 0.005);   // a strip of tape

  // ---- the door and the warning signs ----
  const door = makeDoor({ alongX: false, mid: cz, fixed: cx - hx + t / 2, width: SUB.doorW, height: SUB.doorH, T: t, mat: mat(DOOR), steel: true });
  const dwid = SUB.doorW - 0.06;
  const sign = new THREE.Mesh(new THREE.PlaneGeometry(0.34, 0.46), new THREE.MeshLambertMaterial({ map: signTex() }));
  sign.position.set(dwid / 2, 1.5, 0.03);               // on the outside of the leaf (local +z is out for this wall)
  door.group.add(sign);
  slab(door.group, COL.rust, 0.05, dwid - 0.05, 0.05, 0.35, 0.026, 0.034);      // a rusty kick plate
  slab(door.group, COL.steel, dwid - 0.2, dwid - 0.08, 0.9, 1.1, 0.026, 0.05);   // a big handle
  door.group.userData.noMerge = true;
  door.group.userData.acoustic = 'metal';
  root.add(door.group);
  const wallSign = new THREE.Mesh(new THREE.PlaneGeometry(0.4, 0.54), new THREE.MeshLambertMaterial({ map: signTex() }));
  wallSign.rotation.y = -Math.PI / 2;
  wallSign.position.set(-hx - 0.012, 1.55, 1.2);
  hut.add(wallSign);

  // ---- the cabinet with the wires ----
  const panel = buildPanel({ hut, scene, camera, isPlaying, onCut, bangAt: hut });
  const cb = panel.cabinetBox;
  solid(cb.x0, cb.x1, cb.y0, cb.y1, cb.z0, cb.z1);

  const footprint = { x0: cx - hx - 0.35, z0: cz - hz - 0.2, x1: cx + hx + 0.2, z1: cz + hz + 0.2 };
  return {
    group: root,
    colliders: solids,
    doors: [door],
    navBox: footprint,
    // Sealed like the office: from outside you see in (and hear clearly) only through the open steel door (navObstacles.js).
    sightBoxes: [{ x0: cx - hx, z0: cz - hz, x1: cx + hx, z1: cz + hz, seal: { at: { x: cx - hx, z: cz }, half: SUB.doorW / 2 + 0.1, roofY: H + 0.2, seeY: H, doors: [door] } }],
    /** The alarm's wires and tags (a new raid rolled them): redraw and put everything back. */
    reset(alarm) { panel.reset(); panel.applyTags(alarm); setLamp(true); },
    applyTags: (alarm) => panel.applyTags(alarm),
    /** Every frame while you're in the depot. `active`: aim and prompts only while playing. Returns nothing. */
    update(dt, alarm, active, onWrong) {
      panel.update(dt, alarm, active, (i) => { setLamp(false); onWrong?.(i); });
      if (!lampOut) halo.material.opacity = 0.75 + Math.sin(performance.now() / 90) * 0.03 * Math.random();
    },
    clearAim: () => panel.clearAim(),
  };
}
