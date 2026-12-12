// The space elevator build site (#88): what stands in the courtyard at each stage.
//   stage 0: marked ground (chalk lines, stakes) and a pile of junk
//   1 foundation: a concrete slab with steel rails      4 tether: copper rope into the fog, with a glint
//   2 tower: an aluminium lattice, 22 m                 5 control: a cabin with a radar and blinking lights
//   3 power: transformer, a thick cable on a pole       6 launch: the capsule on its platform
// setStage(n) shows the first n parts; the newest one can grow out of the ground (animate = true).
// Boxes and cylinders only; colours from the moodboard.
import * as THREE from 'three';
import { SITE, GROW_SECONDS } from '../data/courtyard.js';
import { glowTexture } from './textures.js';

const UP = new THREE.Vector3(0, 1, 0);
const std = (color, rough = 0.8, metal = 0, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness: rough, metalness: metal, ...extra });
const basic = (color) => new THREE.MeshBasicMaterial({ color });

function box(parent, sx, sy, sz, x, y, z, material, ry = 0) {
  const m = new THREE.Mesh(new THREE.BoxGeometry(sx, sy, sz), material);
  m.position.set(x, y, z);
  m.rotation.y = ry;
  parent.add(m);
  return m;
}

// A cylinder (or thin box bar) from point a to point b.
const barGeo = new THREE.BoxGeometry(1, 1, 1);
const rodGeo = new THREE.CylinderGeometry(1, 1, 1, 6);
function between(parent, a, b, thickness, material, round = false) {
  const m = new THREE.Mesh(round ? rodGeo : barGeo, material);
  const dir = new THREE.Vector3().subVectors(b, a);
  m.scale.set(thickness, dir.length(), thickness);
  m.quaternion.setFromUnitVectors(UP, dir.clone().normalize());
  m.position.copy(a).addScaledVector(dir, 0.5);
  parent.add(m);
  return m;
}

export function createElevatorSite() {
  const root = new THREE.Group();
  root.name = 'ElevatorSite';
  root.position.set(SITE.x, 0, SITE.z);
  const H = SITE.towerHeight, half = SITE.slab / 2;

  // ---- stage 0: marked ground and junk (always there, the junk is what's left over) ----
  const ground = new THREE.Group();
  const chalk = basic(0xe8dfc8), stakeMat = std(0x5a4632);
  for (const [sx, sz, x, z] of [[SITE.slab, 0.08, 0, -half], [SITE.slab, 0.08, 0, half], [0.08, SITE.slab, -half, 0], [0.08, SITE.slab, half, 0]]) {
    box(ground, sx, 0.02, sz, x, 0.03, z, chalk);
  }
  for (const [x, z] of [[-half, -half], [half, -half], [-half, half], [half, half]]) {
    box(ground, 0.06, 0.9, 0.06, x, 0.45, z, stakeMat);
    box(ground, 0.2, 0.12, 0.02, x + 0.1, 0.8, z, chalk); // a strip of cream tape
  }
  ground.name = 'Marking'; // the node names are read by tools/export_place.js and godot/scripts/elevator_site.gd
  root.add(ground);
  const junk = new THREE.Group();
  const rust = std(0x5a3a26, 0.9, 0.5), steel = std(0x5f5d56, 0.7, 0.6), dirt = std(0x3e3022, 1);
  junk.position.set(-5.2, 0, 4);
  box(junk, 1.2, 0.5, 0.8, 0, 0.25, 0, rust, 0.3);
  box(junk, 0.9, 0.4, 0.7, 0.5, 0.7, 0.1, steel, -0.4);
  box(junk, 1.6, 0.12, 0.3, -0.6, 0.15, 0.9, steel, 0.8);
  box(junk, 0.5, 0.5, 0.5, 0.9, 0.25, -0.7, dirt, 0.2);
  const pipe = new THREE.Mesh(new THREE.CylinderGeometry(0.1, 0.1, 1.8, 8), rust);
  pipe.rotation.set(0.1, 0.4, Math.PI / 2);
  pipe.position.set(-0.2, 0.55, -0.9);
  junk.add(pipe);
  const tyre = new THREE.Mesh(new THREE.TorusGeometry(0.35, 0.14, 6, 12), std(0x2b2d27, 1));
  tyre.rotation.x = Math.PI / 2;
  tyre.position.set(1.4, 0.14, 0.5);
  junk.add(tyre);
  junk.name = 'Junk';
  root.add(junk);
  root.updateMatrixWorld(true);
  const junkBox = new THREE.Box3().setFromObject(junk).expandByScalar(-0.15); // the leftover pile is solid from the start

  // ---- the six parts, each its own group so it can grow ----
  const parts = [];
  const addPart = (axis = 'y') => {
    const group = new THREE.Group();
    root.add(group);
    const part = { group, axis, grow: 1 };
    parts.push(part);
    return group;
  };

  // 1. Foundation: concrete slab and two rusty rails.
  {
    const g = addPart();
    box(g, SITE.slab, 0.4, SITE.slab, 0, 0.2, 0, std(0x5f5d56, 1));
    for (const x of [-1.9, 1.9]) box(g, 0.18, 0.2, SITE.slab - 0.4, x, 0.5, 0, rust);
    for (let z = -2.4; z <= 2.4; z += 0.8) for (const x of [-1.9, 1.9]) box(g, 0.5, 0.06, 0.14, x, 0.42, z, std(0x2b2d27));
  }

  // 2. Tower: aluminium lattice, narrowing towards the top.
  {
    const g = addPart();
    const alu = std(0xa7adaf, 0.5, 0.6);
    const levels = 8, y0 = 0.4;
    const hw = (y) => 1.5 - 1.0 * ((y - y0) / (H - y0));
    const corner = (i, k) => { // k = 0..3 around
      const y = y0 + ((H - y0) * i) / levels, w = hw(y);
      return new THREE.Vector3(k === 0 || k === 3 ? -w : w, y, k < 2 ? -w : w);
    };
    for (let i = 0; i < levels; i++) {
      for (let k = 0; k < 4; k++) {
        between(g, corner(i, k), corner(i + 1, k), 0.12, alu);                      // legs
        between(g, corner(i + 1, k), corner(i + 1, (k + 1) % 4), 0.06, alu);        // ring
        const from = (i + k) % 2 ? corner(i, k) : corner(i, (k + 1) % 4);           // diagonal braces
        const to = (i + k) % 2 ? corner(i + 1, (k + 1) % 4) : corner(i + 1, k);
        between(g, from, to, 0.05, alu);
      }
    }
    box(g, 1.3, 0.25, 1.3, 0, H + 0.1, 0, rust); // the cap the tether is clamped to
  }

  // 3. Power: transformer, thick cable to a pole and on to the block.
  {
    const g = addPart();
    const green = std(0x4a4f3f, 0.6, 0.3), cream = std(0x8f8d84, 0.5);
    box(g, 1.8, 0.2, 1.4, -4.2, 0.1, -1, std(0x5f5d56, 1));
    box(g, 1.4, 1.6, 1.0, -4.2, 1.0, -1, green);
    for (const dx of [-0.4, 0, 0.4]) {
      const insulator = new THREE.Mesh(new THREE.CylinderGeometry(0.07, 0.11, 0.5, 8), cream);
      insulator.position.set(-4.2 + dx, 2.05, -1);
      g.add(insulator);
    }
    const cable = std(0x2b2d27, 0.6);
    const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.1, 0.14, 6.5, 8), std(0x3e3022, 1));
    pole.position.set(-7.5, 3.25, -1);
    g.add(pole);
    box(g, 1.4, 0.1, 0.1, -7.5, 6.2, -1, std(0x3e3022, 1));
    const P = (x, y, z) => new THREE.Vector3(x, y, z);
    // Every line is straight runs meeting at 90 degrees (the pole-to-block span is a gentle slope, > 150 degrees at its bend).
    // A small ball at each bend hides the gap where two rods meet.
    const wire = (pts, thickness) => {
      for (let i = 0; i < pts.length - 1; i++) between(g, pts[i], pts[i + 1], thickness, cable, true);
      for (const q of pts.slice(1, -1)) {
        const ball = new THREE.Mesh(new THREE.SphereGeometry(thickness * 1.1, 6, 5), cable);
        ball.position.copy(q);
        g.add(ball);
      }
    };
    wire([P(-4.2, 2.3, -1), P(-4.2, 6.2, -1), P(-7.5, 6.2, -1), P(-13.9, 8, -1)], 0.05); // straight up, 90 deg turn to the pole, then on to the block wall
    wire([P(-3.3, 0.5, -1), P(-1.5, 0.5, -1), P(-1.5, 0.5, -0.1), P(-1.5, 0.6, -0.1)], 0.09); // thick cable to the tower foot, axis-aligned
  }

  // 4. Tether: a copper rope from the tower cap straight up into the fog, with a faint glint.
  const copperMat = std(0xc87533, 0.35, 0.8, { emissive: 0x3a1d08 });
  const glint = new THREE.Sprite(new THREE.SpriteMaterial({ map: glowTexture(1), color: 0xffe3a8, transparent: true, opacity: 0.8, blending: THREE.AdditiveBlending, depthWrite: false }));
  glint.scale.set(2.2, 2.2, 1);
  {
    const g = addPart();
    g.position.y = H + 0.2; // grows upward from the cap
    const rope = new THREE.Mesh(new THREE.CylinderGeometry(0.09, 0.12, SITE.tetherHeight, 6), copperMat);
    rope.position.y = SITE.tetherHeight / 2;
    g.add(rope);
    g.add(glint);
  }

  // 5. Control cabin: concrete box, lit window, radar dish, blinking lights.
  const blinkA = basic(0xff8a3c), blinkB = basic(0x9fdc7a);
  const dish = new THREE.Group();
  {
    const g = addPart();
    g.position.set(4.6, 0, -5); // origin of this part, so it grows from its own floor
    box(g, 2.4, 2.4, 2.8, 0, 1.2, 0, std(0x8f8d84, 0.95));
    box(g, 2.6, 0.15, 3.0, 0, 2.45, 0, std(0x2b2d27, 1));
    box(g, 0.9, 0.6, 0.06, -0.3, 1.5, 1.42, basic(0xffe3a8)); // the lit window
    box(g, 0.8, 1.7, 0.06, 0.7, 0.85, 1.42, std(0x3a2414, 0.8, 0.3)); // the door
    const mast = new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.05, 1.6, 6), std(0x2b2d27, 0.6, 0.6));
    mast.position.set(0.6, 3.3, -0.4);
    g.add(mast);
    dish.position.set(0.6, 4.1, -0.4);
    const bowl = new THREE.Mesh(new THREE.CylinderGeometry(0.9, 0.15, 0.25, 10), std(0xa7adaf, 0.5, 0.6));
    bowl.rotation.z = Math.PI / 2 - 0.5; // tipped up at the sky
    bowl.position.x = 0.15;
    dish.add(bowl);
    g.add(dish);
    box(g, 0.14, 0.14, 0.14, -0.9, 2.6, 1.3, blinkA);
    box(g, 0.14, 0.14, 0.14, 0.2, 2.6, 1.3, blinkB);
  }

  // 6. Launch capsule on a platform, with its own rope up to the tower cap.
  const capsule = new THREE.Group();
  const capsulePos = new THREE.Vector3(4.6, 0, 1.2);
  const capsuleLamp = basic(0x9fdc7a);
  {
    const g = addPart('all');
    g.position.copy(capsulePos);
    capsule.position.set(0, 0, 0);
    g.add(capsule);
    const hull = std(0xa7adaf, 0.45, 0.6);
    box(capsule, 2.0, 0.3, 2.0, 0, 0.15, 0, std(0x5f5d56, 1));
    const body = new THREE.Mesh(new THREE.CylinderGeometry(0.85, 0.9, 2.4, 14), hull);
    body.position.y = 1.5;
    capsule.add(body);
    const nose = new THREE.Mesh(new THREE.CylinderGeometry(0.08, 0.85, 1.1, 14), hull);
    nose.position.y = 3.25;
    capsule.add(nose);
    const band = new THREE.Mesh(new THREE.CylinderGeometry(0.91, 0.91, 0.25, 14), std(0x5a3a26, 0.8, 0.4));
    band.position.y = 2.2;
    capsule.add(band);
    box(capsule, 0.5, 0.45, 0.1, 0, 1.7, 0.88, basic(0xffe3a8)); // porthole
    box(capsule, 0.6, 1.1, 0.06, 0, 0.95, 0.92, std(0x5f5d56, 0.7, 0.5)); // hatch
    box(capsule, 0.1, 0.1, 0.1, 0.55, 0.85, 0.95, capsuleLamp);
    for (const a of [0, 2.1, 4.2]) { // three little fins
      box(capsule, 0.08, 0.8, 0.6, Math.cos(a) * 0.95, 0.75, Math.sin(a) * 0.95, rust, -a);
    }
    // The rope from the capsule's nose to the tower cap (grows with the capsule's group, so build it in world space below).
  }
  const ropeToTower = new THREE.Group();
  {
    const a = capsulePos.clone().setY(3.8), b = new THREE.Vector3(0, H + 0.2, 0);
    between(ropeToTower, a, b, 0.035, copperMat, true);
    parts[5].group.parent.add(ropeToTower);
  }
  ropeToTower.name = 'Stage6_Rope';
  ['Foundation', 'Tower', 'Power', 'Tether', 'Control', 'Launch'].forEach((n, i) => { parts[i].group.name = `Stage${i + 1}_${n}`; });

  // ---- what the player bumps into, and what E is aimed at ----
  const siteBox = new THREE.Box3();
  const capsuleBox = new THREE.Box3();
  const FAR = 1e6; // a box "switched off": placed where nobody walks
  const off = (b) => b.set(new THREE.Vector3(FAR, 0, FAR), new THREE.Vector3(FAR + 1, 1, FAR + 1));
  off(siteBox); off(capsuleBox);
  // The transformer (part 3) and the cabin (part 5) are solid too; each box is switched on with its part.
  const around = (x, z, hx, hz) => [new THREE.Vector3(SITE.x + x - hx, 0, SITE.z + z - hz), new THREE.Vector3(SITE.x + x + hx, 3, SITE.z + z + hz)];
  const extra = [
    { from: 3, box: new THREE.Box3(), bounds: around(-4.2, -1, 0.9, 0.7) },
    { from: 5, box: new THREE.Box3(), bounds: around(4.6, -5, 1.3, 1.5) },
  ];
  for (const e of extra) off(e.box);

  const invisible = new THREE.MeshBasicMaterial({ transparent: true, opacity: 0, depthWrite: false, side: THREE.DoubleSide });
  const siteHit = new THREE.Mesh(new THREE.BoxGeometry(SITE.slab, 3, SITE.slab), invisible);
  siteHit.position.y = 1.5;
  root.add(siteHit);
  const capsuleHit = new THREE.Mesh(new THREE.CylinderGeometry(1.2, 1.2, 3.6, 8), invisible);
  capsuleHit.position.set(capsulePos.x, 1.8, capsulePos.z);
  root.add(capsuleHit);

  // ---- state ----
  let shown = 0, light = 0;
  const sparkLight = new THREE.PointLight(0xff8a3c, 0, 18, 2);
  sparkLight.position.set(0, 2, 0);
  root.add(sparkLight);

  function setStage(n, animate = false) {
    const grew = animate && n > shown;
    shown = n;
    parts.forEach((part, i) => {
      part.group.visible = i < n;
      if (i === n - 1 && grew) part.grow = 0;      // the new part grows out
      else if (i < n && part.grow < 1 && !grew) part.grow = 1;
    });
    ground.visible = n < 1;
    // Walls only once there is something to bump into.
    if (n >= 1) siteBox.set(new THREE.Vector3(SITE.x - half, 0, SITE.z - half), new THREE.Vector3(SITE.x + half, 3, SITE.z + half));
    else off(siteBox);
    if (n >= 6) capsuleBox.set(new THREE.Vector3(SITE.x + capsulePos.x - 1, 0, SITE.z + capsulePos.z - 1), new THREE.Vector3(SITE.x + capsulePos.x + 1, 3, SITE.z + capsulePos.z + 1));
    else off(capsuleBox);
    for (const e of extra) { if (n >= e.from) e.box.set(...e.bounds); else off(e.box); }
    ropeToTower.visible = n >= 6;
    ropeToTower.scale.y = 1;
    if (grew) light = 1;
  }

  let time = 0;
  return {
    object: root,
    colliders: [siteBox, capsuleBox, junkBox, ...extra.map((e) => e.box)],
    siteHit, capsuleHit,
    capsule, capsulePos, // the capsule's spot inside the site group (add SITE.x / SITE.z for the world)
    towerTop: new THREE.Vector3(SITE.x, H + 0.2, SITE.z),
    setStage,
    get growing() { return parts.some((p, i) => p.group.visible && p.grow < 1); },
    update(dt) {
      time += dt;
      for (const part of parts) {
        if (part.grow >= 1) { part.group.scale.set(1, 1, 1); continue; }
        part.grow = Math.min(1, part.grow + dt / GROW_SECONDS);
        const e = 1 - Math.pow(1 - part.grow, 3); // eases out
        const s = Math.max(0.001, e);
        if (part.axis === 'all') part.group.scale.set(s, s, s);
        else part.group.scale.set(1, s, 1);
      }
      // A flash of orange while something is being welded on.
      light = Math.max(0, light - dt / (GROW_SECONDS + 0.5));
      sparkLight.intensity = light * (20 + 14 * Math.sin(time * 40));
      // Blinking lights, a glint creeping up the tether, a slowly turning dish.
      blinkA.color.setHex(Math.sin(time * 4) > 0 ? 0xff8a3c : 0x3a1d10);
      blinkB.color.setHex(Math.sin(time * 2.2 + 1) > 0.3 ? 0x9fdc7a : 0x1f2a18);
      capsuleLamp.color.setHex(Math.sin(time * 1.5) > -0.2 ? 0x9fdc7a : 0x1f2a18);
      dish.rotation.y += dt * 0.5;
      glint.position.y = 5 + ((time * 9) % 110);
      glint.material.opacity = 0.35 + 0.45 * Math.sin(time * 2.7) ** 2;
    },
  };
}
