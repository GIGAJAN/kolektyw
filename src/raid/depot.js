// The railway depot: a second raid location, by Noze-w-zupie (#55, #57),
// fitted into the game as a "place" like the cellar and the boiler house.
// Night, rails and sleepers, crates to hide behind, and two OKT guards with
// dogs. You walk with the same controls as everywhere else, carry loot in
// the same bag, pay bribes from the same money, and drive home in your car.
//
// The guards (src/raid/guardAI.js) hear you when you move, see you in their
// flashlight beam, and their dogs smell you. Once one sees you he calls you
// over: walk up and pay (E) within 30 s, or he lets the dog go and it bites.
// Stand in front of him and refuse to pay, and he uses the baton (paying
// then costs more). Q throws a sausage to pull a dog away.
import * as THREE from 'three';
import { GuardPost } from './guardAI.js';
import { createCableModel } from './cableModels.js';
import { createDepotHud } from './depotHud.js';
import { createGuardSounds } from './sounds/guardSounds.js';
import { createSpeechBubble } from './guardBubble.js';
import { state } from '../state.js';
import { makeSignpost } from '../ui/decor/place.js'; // invented signs and posters (#38)
import { isOnline, myRole, myNetId, friendList, send, sendTo, onMessage } from '../net/net.js';
import { NET } from '../data/net.js';
import { createGuardHut } from './guardHut.js';
import { rollHutEvent, hutMood } from './hutEvents.js';
import { createHutSounds } from './sounds/hutSounds.js';
import { DEBUG } from '../debug.js';
import { createWarehouse } from './depotWarehouse.js';
import { createShunter, createBoxWagon, createSiding, createCoupling, BUFFER_REACH } from './depotTrain.js';
import { createTruck } from './depotTruck.js';
import { reverseCurve, createTurnout } from './depotTrack.js';
import { createConcreteFence } from './depotFence.js';
import { createSlabRoad } from './depotRoad.js';
import { placeJunk } from './depotJunk.js';

const SIZE = 40;                               // the depot reaches from -40 to +40 m
// The car stands at the start of the slab road, clear of the siding's curve.
const CAR_SPOT = new THREE.Vector3(9.2, 0, 30.5);
const START = new THREE.Vector3(7.4, 0, 27.6);   // next to the car, facing into the depot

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
  const V3 = (x, z) => new THREE.Vector3(x, 0, z);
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

  // The main line runs straight through the depot (x = 0). Near the far end a turnout
  // takes the siding off it in a reverse curve to the goods shed (depotTrack.js).
  const SIDING_X = 16.5, TOE_Z = 36, SIDING_Z = 5;
  const curve = reverseCurve(TOE_Z, SIDING_X, SIDING_Z);
  const turnout = createTurnout(TOE_Z, curve.xAt);
  const inTurnout = (x, z) => z < TOE_Z + 1.6 && z > turnout.endZ;   // it lays its own long sleepers there
  scene.add(createSiding([V3(0, SIZE + 1), V3(0, -SIZE - 1)], 9, { bufferStop: false, skipSleeper: inTurnout }));
  scene.add(turnout.group);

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

  // The guards' hut (kanciapa), off to the side with its door towards the tracks. Some
  // nights one of them sleeps in it, or both drink in it (rolled below, hutEvents.js).
  const hut = createGuardHut().place(-17, -6);
  scene.add(hut.group);
  colliders.push(...hut.colliders());

  // About 50 m from the hut: a siding off the main line, a dead shunter and two graffiti'd
  // wagons on it, the old goods shed beside it, and a rusted lorry behind the shed.
  // The guards walk round all of it (navBoxes) and can't see through it (sightBoxes).
  const navBoxes = [hut.navBox];
  const sightBoxes = [];
  scene.add(createSiding([...curve.points, V3(SIDING_X, -34.5)], 5, { skipSleeper: inTurnout, ballastY: 0.012 }));
  // The shunter and its two wagons, coupled up buffer to buffer as they were left.
  const parked = [];   // [vehicle, centre z]
  const SHUNTER_Z = -0.8;
  const WAGON1_Z = SHUNTER_Z - BUFFER_REACH.shunter - BUFFER_REACH.wagon;
  const WAGON2_Z = WAGON1_Z - 2 * BUFFER_REACH.wagon;
  parked.push([createShunter(), SHUNTER_Z]);
  parked.push([createBoxWagon(52), WAGON1_Z]);
  parked.push([createBoxWagon(417), WAGON2_Z]);
  scene.add(createCoupling(SIDING_X, SHUNTER_Z - BUFFER_REACH.shunter));
  scene.add(createCoupling(SIDING_X, WAGON1_Z - BUFFER_REACH.wagon));
  for (const [v, z] of parked) {
    v.group.position.set(SIDING_X, 0, z);
    scene.add(v.group);
    const half = v.length / 2 - 0.4;
    colliders.push(new THREE.Box3(new THREE.Vector3(SIDING_X - 1.5, 0, z - half), new THREE.Vector3(SIDING_X + 1.5, 4.4, z + half)));
    sightBoxes.push({ x0: SIDING_X - 1.5, z0: z - half, x1: SIDING_X + 1.5, z1: z + half });
  }
  const shed = createWarehouse().place(27, -24);
  scene.add(shed.group);
  colliders.push(...shed.colliders);
  sightBoxes.push(...shed.sightBoxes);
  // The train and the shed count as one block for walking round: the corridor between
  // them is too tight for a guard and his dog, which makes it a good place to hide.
  navBoxes.push({ x0: SIDING_X - 1.6, z0: shed.navBox.z0, x1: shed.navBox.x1, z1: 4.0 });
  const truck = createTruck();
  truck.group.position.set(36.9, 0, -22.5);
  truck.group.rotation.y = 0.15;
  scene.add(truck.group);
  truck.group.updateMatrixWorld(true);
  const truckBox = new THREE.Box3().setFromObject(truck.group);
  truckBox.max.y = 3;
  colliders.push(truckBox);
  const tb = { x0: truckBox.min.x, z0: truckBox.min.z, x1: truckBox.max.x, z1: truckBox.max.z };
  navBoxes.push(tb);
  sightBoxes.push(tb);

  // The goods yard's concrete fence (x 12..39.6, z -39.4..8): a gate for the siding and
  // one for the slab road in its north side, holes and a fallen slab elsewhere.
  const FX0 = 12, FX1 = 39.6, FZ0 = -39.4, FZ1 = 8;
  const fence = createConcreteFence([
    // north side, west to east: the track gate (x 13.6..19.6), the road gate (x 24.6..29.6)
    { a: [FX0, FZ1], b: [FX1, FZ1], gates: [[1.6, 7.6], [12.6, 17.6]], panels: { 5: 'small' }, inward: -1 },
    // west side, north to south (faces the hut): a breach and a fallen slab
    { a: [FX0, FZ1], b: [FX0, FZ0], panels: { 2: 'hole', 6: 'fallen', 9: 'small' } },
    // south side, west to east: one slab gone, one leaning
    { a: [FX0, FZ0], b: [FX1, FZ0], panels: { 4: 'leaning', 5: 'missing' } },
    // east side, south to north
    { a: [FX1, FZ0], b: [FX1, FZ1], panels: { 3: 'small', 8: 'leaning' } },
  ]);
  scene.add(fence.group);
  colliders.push(...fence.colliders);
  sightBoxes.push(...fence.sightBoxes);
  // Guards only need the sides that face the open depot (the others are the map's edge).
  navBoxes.push(...fence.navBoxes.filter((b) => b.z1 > FZ1 - 0.5 || b.x1 < FX0 + 0.5));

  // A road of concrete slabs from where you park to the shed's north gable, through the gate.
  scene.add(createSlabRoad([V3(10.5, 27.5), V3(16, 21.5), V3(27, 13.5), V3(27, 9.5), V3(27, -11.6)]));

  // Junk round the yard: drums, crates, scrap heaps, a broken bicycle. Kept off the guards'
  // beats; the big things are walked round and block the eyes.
  const junk = placeJunk([
    { kind: 'scrap', x: 21.0, z: -3.5, seed: 1, rad: 1.7 },
    { kind: 'drum', x: 31.4, z: 0.6, seed: 2 }, { kind: 'drum', x: 32.0, z: 1.2, seed: 3 },
    { kind: 'drum', x: 31.0, z: 1.4, seed: 4, dent: 0.12 }, { kind: 'drum', x: 30.8, z: -1.4, seed: 5, lying: true, turn: 0.6 },
    { kind: 'crate', x: 36.6, z: -6.2, seed: 6, size: 1.2, turn: 0.2 }, { kind: 'crate', x: 36.6, z: -6.2, seed: 7, size: 0.9, stackOn: 1.2, turn: 0.5 },
    { kind: 'crate', x: 37.6, z: -4.2, seed: 8, size: 1.0, turn: -0.3 }, { kind: 'crate', x: 35.9, z: -8.8, seed: 9, size: 1.1, burst: true, turn: 2.6 },
    { kind: 'bike', x: 38.2, z: -0.8, seed: 10, turn: 1.4 },
    { kind: 'scrap', x: 36.2, z: -33.6, seed: 11, rad: 1.9 },
    { kind: 'drum', x: 34.9, z: -35.9, seed: 12, lying: true, turn: 1.9 }, { kind: 'drum', x: 35.6, z: -36.6, seed: 13, lying: true, turn: 0.2 },
    { kind: 'drum', x: 38.0, z: -30.2, seed: 14 },
    { kind: 'drum', x: 20.7, z: -15.2, seed: 15 }, { kind: 'drum', x: 20.9, z: -16.0, seed: 16, dent: 0.1 },  // a hiding place in the corridor
    { kind: 'crate', x: 24.0, z: 3.6, seed: 17, size: 1.0, turn: 0.4 }, { kind: 'crate', x: 22.9, z: 4.2, seed: 18, size: 0.8, turn: 1.0 },
  ]);
  scene.add(junk.group);
  colliders.push(...junk.colliders);
  sightBoxes.push(...junk.sightBoxes);
  navBoxes.push(...junk.navBoxes);

  const hutSounds = createHutSounds(hut, scene);
  // ?debug&scene=depot&hut=asleep (or vodka, none) forces tonight's roll, for testing.
  const hutForce = DEBUG ? new URLSearchParams(location.search).get('hut') : null;

  // Cables to pick up (same models and E as in the boiler house).
  const pickups = new Set();
  for (const [itemId, x, y, z, turn] of LOOT) {
    const model = createCableModel(itemId);
    model.position.set(x, y, z);
    model.rotation.y = turn;
    scene.add(model);
    pickups.add(model);
  }
  // Two more round the goods shed: in the tight corridor behind the wagons, and by the lorry.
  for (const [itemId, x, z, turn] of [['lead_sheathed_cable', 20.2, -33.2, 0.4], ['power_cable_copper', 34.9, -27.5, 1.1]]) {
    const model = createCableModel(itemId);
    model.position.set(x, 0, z);
    model.rotation.y = turn;
    scene.add(model);
    pickups.add(model);
  }
  // The guards keep a confiscated coil in the hut, by the TV: worth it only if they're out.
  {
    const coil = createCableModel('telephone_cable');
    coil.position.copy(hut.lootSpot);
    coil.rotation.y = 0.7;
    scene.add(coil);
    pickups.add(coil);
  }

  // ---- guards ----
  const hud = createDepotHud();
  let noise = 0;
  let caughtTimer = 0;

  // Caught by a dog, or beaten to the ground: a red flash, then you're sent home
  // and lose part of the bag.
  function caught(text = 'ZŁAPANY') {
    if (caughtTimer > 0) return;
    caughtTimer = 2.2;
    hud.caught(true, text);
  }

  // Baton blows. Health only matters inside the depot, so it lives here and is
  // full again every time you arrive or get sent back to the car.
  let health = 100;
  const push = new THREE.Vector3();
  function hit(damage, from, source = 'baton') {
    if (caughtTimer > 0) return;
    health = Math.max(0, health - damage);
    hud.health(health);
    hud.hurt();
    noise = Math.min(100, noise + 20);
    // Knocked back a step, away from him.
    push.subVectors(camera.position, from).setY(0);
    if (push.lengthSq() > 1e-6) camera.position.addScaledVector(push.normalize(), 0.7);
    if (health <= 0) {
      // You're down: whoever was after you is satisfied (on a friend's computer the host decides).
      if (mirroring()) send({ t: 'gdown' });
      else for (const p of posts) if (p.isHostile() && isMe(p.targetId)) p.playerDown();
      caught(source === 'dog' ? 'POGRYZIONY' : 'POBITY');
    }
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
    // A baton blow or a dog bite landed on the player he is dealing with.
    onHit: (d, from, source) => (isMe(post.targetId)
      ? hit(d, from, source)
      : sendTo(post.targetId, { t: 'ghit', d, x: from.x, z: from.z, s: source })),
  });
  const shared = { scene };
  // Each guard starts at the point of his route that is farthest from where you
  // arrive, so you hear him coming (keys, muttering) before he can notice you.
  const farthestFromStart = (route) =>
    route.reduce((best, p, i) => (p.distanceTo(START) > route[best].distanceTo(START) ? i : best), 0);
  // КАБАН walks the main line, past his hut and down along the train; СУХАРЬ walks a
  // loop right round the siding, the goods shed and the lorry.
  const route1 = [V(-4, 17), V(-4, -2), V(-11, -10.5), V(4, -16), V(11, -35), V(10, -6), V(4, 13)];
  const route2 = [V(13.2, 6), V(13.2, -16), V(13.2, -38.2), V(33.6, -38.2), V(33.6, -24), V(33.6, 5.5), V(24, 6)];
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
      onHit: (d, from, source) => routed.onHit?.(d, from, source),
      variant,
      waypoints: route,
      startIndex: farthestFromStart(route),
    });
    Object.assign(routed, forTarget(post));
    post.bubble = createSpeechBubble(post.guard);
    guardSounds.push(createGuardSounds(post, scene));
    return post;
  };
  const posts = [makePost('kaban', route1), makePost('suchar', route2)];
  for (const p of posts) { p.nav = navBoxes; p.sightBoxes = sightBoxes; }
  // Back to their start points for a new raid, and a fresh roll for the hut.
  const resetGuards = () => { for (const p of posts) p.reset(); rollHutEvent(posts, hut, hutForce); };
  rollHutEvent(posts, hut, hutForce);
  let activeAt = 0; // when I was last in the depot (update runs only then)
  const here = () => performance.now() - activeAt < 250;
  const mirroring = () => myRole() === 'guest' && performance.now() - lastSnapAt < 2000; // a friend: draw the host's guards
  let lastSnapAt = -1e9;
  let snaps = null;

  // E: pay the guard who's shaking you down — or beating you, which costs more —
  // from your real money.
  window.addEventListener('keydown', (e) => {
    if (!isPlaying() || e.repeat) return;
    if (e.code === 'KeyE') {
      const post = posts.find((p) => p.price() > 0 && isMe(p.targetId));
      if (!post) {
        // He is calling you but you're not next to him yet: the money changes hands face to face.
        if (posts.some((p) => p.state === 'summon' && isMe(p.targetId))) hud.notice('Podejdź bliżej do strażnika, żeby mu zapłacić.');
        return;
      }
      if (!post) return;
      const price = post.price();
      if (state.money < price) {
        hud.notice(`Nie masz ${price} rub. Uciekaj albo rzuć psu kiełbasę (Q).`);
        return;
      }
      if (mirroring()) { send({ t: 'gpay', i: posts.indexOf(post) }); return; } // the host decides; money comes off on 'gpaid'
      if (post.pay()) state.money -= price;
    }
    if (e.code === 'KeyQ') throwSausage();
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
  onMessage('gpaid', (msg) => { if (myRole() === 'guest') state.money -= Number(msg.price) || 0; });
  onMessage('ghit', (msg) => {
    if (myRole() !== 'guest' || !here()) return;
    hit(Number(msg.d) || 0, new THREE.Vector3(Number(msg.x) || 0, 0, Number(msg.z) || 0), msg.s);
  });
  // Host: a friend went down under the baton or the dog; whoever was after them stops.
  onMessage('gdown', (msg) => {
    if (myRole() !== 'host') return;
    for (const p of posts) if (p.isHostile() && p.targetId === msg.id) p.playerDown();
  });
  // Host: a friend pays the guard shaking THEM down, or throws a sausage.
  onMessage('gpay', (msg) => {
    if (myRole() !== 'host') return;
    const post = posts[msg.i];
    if (!post || post.targetId !== msg.id) return;
    const price = post.price();
    if (price > 0 && post.pay()) sendTo(msg.id, { t: 'gpaid', price });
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
    if (here()) list.push({ id: isOnline() ? myNetId() : null, position: camera.position, moving: player.isMoving(), running: player.isRunning() });
    if (myRole() === 'host') {
      const now = performance.now();
      for (const f of friendList()) {
        if (f.place !== 'depot' || now - f.seen > NET.forgetAfter * 1000) continue;
        list.push({ id: f.id, position: new THREE.Vector3(f.x, 1.7, f.z), moving: f.moving, running: f.running });
      }
    }
    return list;
  }
  const flat2 = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
  // The one he's already busy with, else the nearest.
  function targetFor(post, players) {
    const busy = ['summon', 'shakedown', 'beat', 'release', 'chase', 'bribed'].includes(post.state);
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
      if (occupied) { occupied = false; resetGuards(); }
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
    spawn: { position: START, lookAt: new THREE.Vector3(5, 1.4, 0) },
    far: 60,
    toneMapping: THREE.NoToneMapping,
    update(dt) {
      hud.show(true);
      hud.update(dt);
      activeAt = performance.now();
      const me = { position: camera.position, moving: player.isMoving(), running: player.isRunning() };
      if (mirroring() && snaps) posts.forEach((p, i) => snaps[i] && p.applySnapshot(snaps[i], dt)); // a friend: the host's guards
      else simulate(dt); // alone or the host
      posts.forEach((p, i) => { guardSounds[i].update(dt, me); p.bubble.update(dt, camera); });
      if (mirroring() && promptUntil && performance.now() > promptUntil) { hud.prompt(null); promptUntil = 0; }

      const near = posts.reduce((a, b) =>
        (a.guard.position.distanceTo(camera.position) < b.guard.position.distanceTo(camera.position) ? a : b));
      hud.nearestGuard(near.state, near.guard.position.distanceTo(camera.position), near.variant);
      const mood = hutMood(posts);    // from the guards' states, so friends see the same hut
      hut.setMood(mood);
      hut.update(dt);
      hutSounds.update(dt, mood);

      if (caughtTimer > 0) {
        caughtTimer -= dt;
        if (caughtTimer <= 0) {
          hud.caught(false);
          health = 100;
          hud.health(health);
          failRaid('caught');
        }
      }
      noise = Math.max(0, noise - 9 * dt);
      hud.noise(noise);
    },
    onLeave() {
      hud.show(false);
      caughtTimer = 0;
      health = 100;
      hud.health(health);
      for (const g of guardSounds) g.stop();
      hutSounds.stop();
      for (const p of posts) p.bubble.hide();
      // The depot is built once, so put the guards and dogs back at their start points
      // (new names, on the lead, fresh arrival grace) for the next raid. In a room the
      // guards stay as they are while a friend is still in the depot.
      activeAt = 0;
      // (With friends still here, the host's background loop resets them once the depot empties.)
      const friendsHere = myRole() === 'host' && friendList().some((f) => f.place === 'depot');
      if (!friendsHere && !mirroring()) { resetGuards(); occupied = false; }
      noise = 0;
    },
  };
  return place;
}
