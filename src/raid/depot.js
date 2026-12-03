// The railway depot: a second raid location, by Noze-w-zupie (#55, #57),
// fitted into the game as a "place" like the cellar and the boiler house.
// Night, rails and sleepers, crates to hide behind, and two OKT guards with
// dogs. You walk with the same controls as everywhere else, carry loot in
// the same bag, pay bribes from the same money, and drive home in your car.
//
// The guards (src/raid/guardAI.js) hear you when you move, see you in their
// flashlight beam, and their dogs smell you. E pays a bribe when one is
// shaking you down; Q throws a sausage to pull a dog away.
import * as THREE from 'three';
import { GuardPost } from './guardAI.js';
import { GUARD_TUNING } from '../data/guards.js';
import { createCableModel } from './cableModels.js';
import { createDepotHud } from './depotHud.js';
import { createGuardSounds } from './sounds/guardSounds.js';
import { state } from '../state.js';
import { makeSignpost } from '../ui/decor/place.js'; // invented signs and posters (#38)

const SIZE = 40;                               // the depot reaches from -40 to +40 m
const CAR_SPOT = new THREE.Vector3(3.4, 0, 25);
const START = new THREE.Vector3(0, 0, 21.5);   // next to the car, facing into the depot

// Loot lying around: railway cable is the reason to come here.
const LOOT = [
  ['catenary_wire', -2.4, 0, 6, 0.1],          // between the tracks
  ['telephone_cable', -7.8, 0, -4.6, 0.6],     // behind a crate
  ['lead_sheathed_cable', 6.2, 0, -11.5, 1.2],
  ['power_cable_copper', -10.5, 0, 12.4, 0.3],
  ['catenary_wire', 2.6, 0, -24, -0.2],        // deep in, near the second guard
];

// camera, player: shared with the rest of the game. isPlaying: not paused and in the depot.
export function createDepot({ camera, player, isPlaying, failRaid }) {
  const scene = new THREE.Scene();
  const fogColor = 0x191c18; // a touch lighter than before, with a cold sky behind it, so the far end has depth
  scene.background = new THREE.Color(0x232a2c);
  scene.fog = new THREE.Fog(fogColor, 6, 50);

  const flat = (c) => new THREE.MeshLambertMaterial({ color: c, flatShading: true });
  const colliders = [];
  const solid = (mesh) => {
    mesh.updateMatrixWorld(true);
    colliders.push(new THREE.Box3().setFromObject(mesh));
  };

  scene.add(new THREE.AmbientLight(0x6b7a6b, 0.5));
  const moon = new THREE.DirectionalLight(0x9fb0c0, 0.35);
  moon.position.set(-8, 14, 6);
  scene.add(moon);

  const ground = new THREE.Mesh(new THREE.PlaneGeometry(SIZE * 2 + 10, SIZE * 2 + 10), flat(0x2b2b26));
  ground.rotation.x = -Math.PI / 2;
  scene.add(ground);

  // Rails and sleepers, so it reads as a depot and not an empty field.
  for (const x of [-1.2, 1.2]) {
    const rail = new THREE.Mesh(new THREE.BoxGeometry(0.12, 0.12, SIZE * 2), flat(0x4a4338));
    rail.position.set(x, 0.12, 0);
    scene.add(rail);
  }
  for (let z = -38; z < 38; z += 2.2) {
    const sleeper = new THREE.Mesh(new THREE.BoxGeometry(3.2, 0.1, 0.42), flat(0x332c24));
    sleeper.position.set(0, 0.05, z);
    scene.add(sleeper);
  }

  // Signposts: a stencilled warning by the tracks, a poster board near the start, a shop sign deeper in.
  for (const [content, x, z, turn] of [[{ sign: 'noEntry' }, -3.8, 14, 0.15], [{ poster: 3 }, 5.4, 9, -0.2], [{ sign: 'shop3' }, 3.6, -8, 0.1]]) {
    const post = makeSignpost(content, turn);
    post.position.set(x, 0, z);
    scene.add(post);
  }

  // Crates to hide behind: they block the guard's eyes, never the dog's nose.
  const crateMat = flat(0x4a3f2e);
  for (const [x, z, s, turn] of [[-7, -6, 1.3, 0.4], [6, 4, 1.1, 1.1], [-9, 10, 1.6, 0.2], [8, -13, 1.2, 0.8], [-5, 20, 1.4, 0.5], [10, 16, 1.0, 1.3]]) {
    const crate = new THREE.Mesh(new THREE.BoxGeometry(s, s, s), crateMat);
    crate.position.set(x, s / 2, z);
    crate.rotation.y = turn; // fixed, so everyone gets the same depot
    scene.add(crate);
    solid(crate);
  }

  // Invisible fence around the edge so you can't walk off into the dark.
  for (const [x0, x1, z0, z1] of [[-SIZE, SIZE, -SIZE - 1, -SIZE], [-SIZE, SIZE, SIZE, SIZE + 1], [-SIZE - 1, -SIZE, -SIZE, SIZE], [SIZE, SIZE + 1, -SIZE, SIZE]]) {
    colliders.push(new THREE.Box3(new THREE.Vector3(x0, 0, z0), new THREE.Vector3(x1, 3, z1)));
  }

  // Your car, parked where you came in. Look at it and press E to drive home.
  const car = new THREE.Group();
  const carBody = new THREE.Mesh(new THREE.BoxGeometry(1.7, 0.6, 3.9), flat(0x3b4038));
  carBody.position.set(0, 0.62, 0);
  const carCabin = new THREE.Mesh(new THREE.BoxGeometry(1.5, 0.52, 1.9), flat(0x2f332c));
  carCabin.position.set(0, 1.14, -0.15);
  car.add(carBody, carCabin);
  for (const [wx, wz] of [[-0.82, 1.3], [0.82, 1.3], [-0.82, -1.3], [0.82, -1.3]]) {
    const wheel = new THREE.Mesh(new THREE.CylinderGeometry(0.33, 0.33, 0.2, 10), flat(0x171514));
    wheel.rotation.z = Math.PI / 2;
    wheel.position.set(wx, 0.33, wz);
    car.add(wheel);
  }
  car.position.copy(CAR_SPOT);
  car.rotation.y = 0.3;
  scene.add(car);
  solid(car);

  // Cables to pick up (same models and E as in the boiler house).
  const pickups = new Set();
  for (const [itemId, x, y, z, turn] of LOOT) {
    const model = createCableModel(itemId);
    model.position.set(x, y, z);
    model.rotation.y = turn;
    scene.add(model);
    pickups.add(model);
  }

  // ---- guards ----
  const hud = createDepotHud();
  let noise = 0;
  let caughtTimer = 0;

  // Caught by a dog: a red flash, then you're sent home and lose part of the bag.
  function caught() {
    if (caughtTimer > 0) return;
    caughtTimer = 2.2;
    hud.caught(true);
  }

  const V = (x, z) => new THREE.Vector3(x, 0, z);
  const shared = {
    scene,
    onSay: (line) => hud.say(line),
    onPrompt: (text) => hud.prompt(text),
    onCaught: caught,
    onNoise: (n) => { noise = Math.min(100, noise + n); },
  };
  // Each guard starts at the point of his route that is farthest from where you
  // arrive, so you hear him coming (keys, muttering) before he can notice you.
  const farthestFromStart = (route) =>
    route.reduce((best, p, i) => (p.distanceTo(START) > route[best].distanceTo(START) ? i : best), 0);
  const route1 = [V(-4, 17), V(-4, -2), V(4, -10), V(4, 13)];
  const route2 = [V(9, -18), V(-9, -22), V(-9, 2), V(9, -4)];
  // Each guard gets his own sounds (keys, steps, muttering, his dog). A line on the
  // HUD also plays as a murmur or a shout from that guard.
  const guardSounds = [];
  const makePost = (variant, route) => {
    const index = guardSounds.length;
    const post = new GuardPost({
      ...shared,
      onSay: (line) => { hud.say(line); guardSounds[index].say(line); },
      variant,
      waypoints: route,
      startIndex: farthestFromStart(route),
    });
    guardSounds.push(createGuardSounds(post, scene));
    return post;
  };
  const posts = [makePost('kaban', route1), makePost('suchar', route2)];

  // E: pay the guard who's shaking you down, from your real money.
  window.addEventListener('keydown', (e) => {
    if (!isPlaying() || e.repeat) return;
    if (e.code === 'KeyE') {
      const post = posts.find((p) => p.state === 'shakedown');
      if (!post) return;
      if (state.money < GUARD_TUNING.bribePrice) {
        hud.notice(`Nie masz ${GUARD_TUNING.bribePrice} rub. Uciekaj albo rzuć psu kiełbasę (Q).`);
        return;
      }
      if (post.pay()) state.money -= GUARD_TUNING.bribePrice;
    }
    if (e.code === 'KeyQ') throwSausage();
  });

  // Q: a sausage lands 6 m ahead of you; the nearest dog goes for it.
  const lookDir = new THREE.Vector3();
  function throwSausage() {
    camera.getWorldDirection(lookDir);
    lookDir.y = 0;
    lookDir.normalize();
    const spot = camera.position.clone().addScaledVector(lookDir, 6).setY(0);
    const sausage = new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.09, 0.09), flat(0x8a4232));
    sausage.position.copy(spot).setY(0.05);
    scene.add(sausage);
    setTimeout(() => scene.remove(sausage), 12000);
    const nearest = posts.reduce((a, b) => (a.dog.position.distanceTo(spot) < b.dog.position.distanceTo(spot) ? a : b));
    nearest.throwSausage(spot);
  }

  // "🚂 Zajezdnia" button, shown in the cellar so you can pick this raid.
  const travel = document.createElement('button');
  travel.textContent = '🚂 Na zajezdnię (noc)';
  travel.style.cssText = 'position:fixed;top:124px;right:14px;z-index:10;display:none;padding:8px 14px;cursor:pointer;' +
    'color:#e8dfc8;background:rgba(20,18,15,.75);border:1px solid #6b604c;border-radius:4px;font:bold 14px monospace;';
  document.body.appendChild(travel);

  const place = {
    scene,
    // onGo: what to do when the button is clicked (main.js switches to the depot).
    showTravelButton(visible, onGo) {
      travel.style.display = visible ? 'block' : 'none';
      travel.onclick = (e) => { e.stopPropagation(); onGo?.(); };
    },
    colliders,
    pickups,
    car,
    posts, // the guards, for anyone who wants to check what they're doing
    spawn: { position: START, lookAt: new THREE.Vector3(0, 1.4, 0) },
    far: 60,
    toneMapping: THREE.NoToneMapping,
    update(dt) {
      hud.show(true);
      hud.update(dt);
      const me = { position: camera.position, moving: player.isMoving(), running: player.isRunning() };
      posts.forEach((p, i) => { p.update(dt, me); guardSounds[i].update(dt, me); });

      const near = posts.reduce((a, b) =>
        (a.guard.position.distanceTo(camera.position) < b.guard.position.distanceTo(camera.position) ? a : b));
      hud.nearestGuard(near.state, near.guard.position.distanceTo(camera.position));

      if (caughtTimer > 0) {
        caughtTimer -= dt;
        if (caughtTimer <= 0) {
          hud.caught(false);
          failRaid('caught');
        }
      }
      noise = Math.max(0, noise - 9 * dt);
      hud.noise(noise);
    },
    onLeave() {
      hud.show(false);
      caughtTimer = 0;
      for (const g of guardSounds) g.stop();
      // The depot is built once, so put the guards and dogs back at their start points
      // (new names, on the lead, fresh arrival grace) for the next raid.
      for (const p of posts) p.reset();
      noise = 0;
    },
  };
  return place;
}
