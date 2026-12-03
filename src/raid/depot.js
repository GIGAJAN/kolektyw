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
import { createSpeechBubble, createAwarenessMark } from './guardBubble.js';
import { currentNoise, currentVisibility, currentBodyPoints, currentHidden } from './stealth.js';
import { SPOT } from '../data/stealth.js';
import { CONTROLS } from '../data/controls.js';
import { state } from '../state.js';
import { addWagons } from './depotWagons.js';
import { createLadders } from './ladders.js';
import { createHiding } from './hiding.js';
import { makeSignpost } from '../ui/decor/place.js'; // invented signs and posters (#38)
import { isOnline, myRole, myNetId, friendList, send, sendTo, onMessage } from '../net/net.js';
import { NET } from '../data/net.js';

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

// Multiplayer: the host's computer is the guards' only brain. It runs them for
// everyone in the depot (even while the host is somewhere else) and sends a
// picture of them about 12 times a second; friends only draw that picture and
// send their bribes and sausages to the host. Alone, nothing changes.
const SNAP_EVERY = 1 / 12;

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

  // Freight wagons on the track: walk round them, or lie down (V) and crawl under (#147).
  const wagons = addWagons(scene);
  colliders.push(...wagons.colliders);

  const crateCount = colliders.length; // everything so far (crates, wagons) blocks a guard's eyes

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

  // Ladders up the wagon ends (#148): from the roof you see far, but you stand out against the sky.
  const ladders = createLadders({ camera, player, ladders: wagons.ladders });
  // Or hide inside one (#152): the guard walks past, his dog may still sniff you out.
  const hiding = createHiding({ camera, player, isPlaying });
  hiding.setItems(wagons.spots);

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
  const isMe = (id) => id === null || id === undefined || id === myNetId() || !isOnline();
  // Each guard is dealing with one player at a time; what he does goes to that player.
  const lastPrompt = new Map(); // friend id -> { text, at }: the bribe prompt, sent only when it changes
  const forTarget = (post) => ({
    onPrompt: (text) => {
      if (isMe(post.targetId)) { hud.prompt(text); return; }
      const was = lastPrompt.get(post.targetId), now = performance.now();
      if (was && was.text === text && now - was.at < 400) return;
      lastPrompt.set(post.targetId, { text, at: now });
      sendTo(post.targetId, { t: 'gprompt', text });
    },
    onCaught: () => (isMe(post.targetId) ? caught() : sendTo(post.targetId, { t: 'gcaught' })),
    onNoise: (n) => (isMe(post.targetId) ? (noise = Math.min(100, noise + n)) : sendTo(post.targetId, { t: 'gnoise', n })),
  });
  const shared = { scene };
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
    const routed = {};
    const post = new GuardPost({
      ...shared,
      onSay: (line) => {
        if (here()) {
          post.bubble.say(line);                          // everyone sees it above his head
          guardSounds[index].say(line);
          if (isMe(post.targetId)) hud.say(line);         // subtitles only when he means you
        }
        if (myRole() === 'host') send({ t: 'gsay', i: index, line, to: post.targetId }); // everyone in the depot hears him
      },
      onPrompt: (text) => routed.onPrompt?.(text),
      onCaught: () => routed.onCaught?.(),
      onNoise: (n) => routed.onNoise?.(n),
      variant,
      waypoints: route,
      startIndex: farthestFromStart(route),
      blockers: colliders.slice(0, crateCount), // crates and wagons: they block his eyes, never the dog's nose
    });
    Object.assign(routed, forTarget(post));
    post.bubble = createSpeechBubble(post.guard);
    post.mark = createAwarenessMark(post.guard);
    guardSounds.push(createGuardSounds(post, scene));
    return post;
  };
  const posts = [makePost('kaban', route1), makePost('suchar', route2)];
  let activeAt = 0; // when I was last in the depot (update runs only then)
  const here = () => performance.now() - activeAt < 250;
  const mirroring = () => myRole() === 'guest' && performance.now() - lastSnapAt < 2000; // a friend: draw the host's guards
  let lastSnapAt = -1e9;
  let snaps = null;

  // F (CONTROLS.use): pay the guard who's shaking you down, from your real money.
  window.addEventListener('keydown', (e) => {
    if (!isPlaying() || e.repeat) return;
    if (e.code === CONTROLS.use.code) {
      const post = posts.find((p) => p.state === 'shakedown' && isMe(p.targetId));
      if (!post) return;
      if (state.money < GUARD_TUNING.bribePrice) {
        hud.notice(`Nie masz ${GUARD_TUNING.bribePrice} rub. Uciekaj albo rzuć psu kiełbasę (${CONTROLS.sausage.label}).`);
        return;
      }
      if (mirroring()) { send({ t: 'gpay', i: posts.indexOf(post) }); return; } // the host decides; money comes off on 'gpaid'
      if (post.pay()) state.money -= GUARD_TUNING.bribePrice;
    }
  });
  // G (CONTROLS.sausage): throw a sausage to the dog. Q / E are for leaning now.
  window.addEventListener('keydown', (e) => {
    if (e.code === CONTROLS.sausage.code && !e.repeat && isPlaying()) throwSausage();
  });

  // ---- multiplayer messages ----
  onMessage('gsnap', (msg) => { if (myRole() === 'guest' && Array.isArray(msg.p)) { snaps = msg.p; lastSnapAt = performance.now(); } });
  onMessage('gsay', (msg) => {
    if (myRole() !== 'guest' || !here() || !msg.line || !posts[msg.i]) return;
    posts[msg.i].bubble.say(msg.line);
    guardSounds[msg.i].say(msg.line);
    if (msg.to === myNetId()) hud.say(msg.line);
  });
  onMessage('gprompt', (msg) => { if (myRole() === 'guest') { hud.prompt(msg.text ?? null); promptUntil = performance.now() + 700; } });
  onMessage('gcaught', () => { if (myRole() === 'guest' && here()) caught(); });
  onMessage('gnoise', (msg) => { if (myRole() === 'guest') noise = Math.min(100, noise + (Number(msg.n) || 0)); });
  onMessage('gpaid', () => { if (myRole() === 'guest') state.money -= GUARD_TUNING.bribePrice; });
  // Host: a friend pays the guard shaking THEM down, or throws a sausage.
  onMessage('gpay', (msg) => {
    if (myRole() !== 'host') return;
    const post = posts[msg.i];
    if (post && post.state === 'shakedown' && post.targetId === msg.id && post.pay()) sendTo(msg.id, { t: 'gpaid' });
  });
  onMessage('gsausage', (msg) => {
    if (myRole() !== 'host') return;
    const spot = new THREE.Vector3(Number(msg.x) || 0, 0, Number(msg.z) || 0);
    if (here()) dropSausage(spot);
    feedNearestDog(spot);
  });
  let promptUntil = 0;

  // Everyone in the depot, as the guards see them: me (if I'm here) and friends.
  function playersHere() {
    const list = [];
    if (here()) list.push({ id: isOnline() ? myNetId() : null, position: camera.position, moving: player.isMoving(), running: player.isRunning(), noise: currentNoise(), vis: currentVisibility(), hidden: currentHidden(), points: currentBodyPoints() ?? undefined });
    if (myRole() === 'host') {
      const now = performance.now();
      for (const f of friendList()) {
        if (f.place !== 'depot' || now - f.seen > NET.forgetAfter * 1000) continue;
        // A friend's head, chest and knees, from where they stand and whether they crouch.
        const h = f.crouch ? 1.05 : 1.7;
        const points = [new THREE.Vector3(f.x, h, f.z), new THREE.Vector3(f.x, h * 0.72, f.z), new THREE.Vector3(f.x, 0.45, f.z)];
        list.push({ id: f.id, position: points[0], points, moving: f.moving, running: f.running, noise: f.noise, vis: f.vis });
      }
    }
    return list;
  }
  const flat2 = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
  // The one he's already busy with, else the nearest.
  function targetFor(post, players) {
    const busy = ['approach', 'shakedown', 'release', 'chase', 'bribed'].includes(post.state);
    const current = busy && players.find((p) => p.id === post.targetId);
    if (current) return current;
    return players.reduce((a, b) => (flat2(a.position, post.guard.position) <= flat2(b.position, post.guard.position) ? a : b));
  }

  // Run the guards (alone, or as the host for everyone). Returns false if nobody is here.
  let snapTimer = 0;
  let occupied = false;
  function simulate(dt) {
    const players = playersHere();
    if (players.length === 0) {
      // The depot is empty again: guards and dogs back to their posts, like after a solo raid.
      if (occupied) { occupied = false; for (const p of posts) p.reset(); }
      return false;
    }
    occupied = true;
    posts.forEach((p) => p.update(dt, targetFor(p, players)));
    if (myRole() === 'host') {
      snapTimer += dt;
      if (snapTimer >= SNAP_EVERY) { snapTimer = 0; send({ t: 'gsnap', p: posts.map((p) => p.snapshot()) }); }
    }
    return true;
  }

  // Host in the cellar while friends are in the depot: the guards keep going.
  let bgLast = performance.now();
  setInterval(() => {
    const now = performance.now();
    let left = Math.min(1, (now - bgLast) / 1000); // a hidden tab ticks only once a second: catch up in small steps
    bgLast = now;
    if (myRole() !== 'host' || here()) return;
    while (left > 1e-3) { const step = Math.min(0.05, left); simulate(step); left -= step; }
  }, 50);

  // Q: a sausage lands 6 m ahead of you; the nearest dog goes for it.
  const lookDir = new THREE.Vector3();
  function throwSausage() {
    camera.getWorldDirection(lookDir);
    lookDir.y = 0;
    lookDir.normalize();
    const spot = camera.position.clone().addScaledVector(lookDir, 6).setY(0);
    dropSausage(spot);
    if (mirroring()) send({ t: 'gsausage', x: spot.x, z: spot.z }); // the host's dog goes for it
    else feedNearestDog(spot);
  }
  function dropSausage(spot) {
    const sausage = new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.09, 0.09), flat(0x8a4232));
    sausage.position.copy(spot).setY(0.05);
    scene.add(sausage);
    setTimeout(() => scene.remove(sausage), 12000);
  }
  function feedNearestDog(spot) {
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
    outdoors: true, // up on a wagon roof your outline shows against the sky (stealth.js)
    toneMapping: THREE.NoToneMapping,
    update(dt) {
      hud.show(true);
      hud.update(dt);
      if (isPlaying()) ladders.update(); else ladders.reset();
      hiding.update();
      activeAt = performance.now();
      const me = { position: camera.position, moving: player.isMoving(), running: player.isRunning() };
      if (mirroring() && snaps) posts.forEach((p, i) => snaps[i] && p.applySnapshot(snaps[i], dt)); // a friend: the host's guards
      else simulate(dt); // alone or the host
      posts.forEach((p, i) => {
        guardSounds[i].update(dt, me);
        p.bubble.update(dt, camera);
        p.mark.update(p.awareness, ['approach', 'shakedown', 'release', 'chase'].includes(p.state), SPOT.markFrom);
      });
      if (mirroring() && promptUntil && performance.now() > promptUntil) { hud.prompt(null); promptUntil = 0; }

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
      ladders.reset();
      hiding.reset();
      caughtTimer = 0;
      for (const g of guardSounds) g.stop();
      for (const p of posts) { p.bubble.hide(); p.mark.hide(); }
      // The depot is built once, so put the guards and dogs back at their start points
      // (new names, on the lead, fresh arrival grace) for the next raid. In a room the
      // guards stay as they are while a friend is still in the depot.
      activeAt = 0;
      // (With friends still here, the host's background loop resets them once the depot empties.)
      const friendsHere = myRole() === 'host' && friendList().some((f) => f.place === 'depot');
      if (!friendsHere && !mirroring()) { for (const p of posts) p.reset(); occupied = false; }
      noise = 0;
    },
  };
  return place;
}
