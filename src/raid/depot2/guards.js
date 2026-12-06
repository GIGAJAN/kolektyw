// The new depot's people (#314, stage 3b): two OKT guards on their beats, their hut, the signalman in his box, the dog on the
// graveyard wire and the railway worker by the goods train. All wired the way the old depot (depot.js) wires its guards:
// same GuardPost, same bribes, baton, dogs, hut roll, office-alarm cordon (one guard searches inside, #295), thinking levels
// (aiLevels.js), HUD bars. What is new here: the beats (data/depot2Guards.js ROUTES), the obstacle lists sorted from the colliders
// (guardsWorld.js), the signalman (signalman.js) and the yard dog (yardDog.js). Pathing code is the old one, untouched.
import * as THREE from 'three';
import { GuardPost, HOSTILE_STATES } from '../guardAI.js';
import { createGuardSounds } from '../sounds/guardSounds.js';
import { createHutSounds } from '../sounds/hutSounds.js';
import { createSpeechBubble, createAwarenessMark, canHearLine } from '../guardBubble.js';
import { currentNoise, currentVisibility, currentBodyPoints, currentHidden } from '../stealth.js';
import { setWatchers } from '../stealthBars.js';
import { createRailWorker } from '../workerAI.js';
import { createHiding } from '../hiding.js';
import { createKennel } from '../dogKennel.js';
import { createOfficeNav } from '../officeNav.js';
import { createHutNav } from '../hutNav.js';
import { rollHutEvent, hutMood } from '../hutEvents.js';
import { ringPoints, assignRing } from '../officeCordon.js';
import { createAiLevels } from '../aiLevels.js';
import { createAiDebug } from '../aiDebug.js';
import { isOnline, myRole, myNetId, friendList } from '../../net/net.js';
import { NET } from '../../data/net.js';
import { SPOT } from '../../data/stealth.js';
import { GUARD_TUNING } from '../../data/guards.js';
import { PLACES as P } from '../../data/depot2.js';
import { ROUTES, CREW, HUT, WORKER, YARD_DOG } from '../../data/depot2Guards.js';
import { DEBUG } from '../../debug.js';
import { createGuardWorld } from './guardsWorld.js';
import { createGuardPlayer } from './guardsPlayer.js';
import { installGuardNet } from './guardsNet.js';
import { createSignalman } from './signalman.js';
import { createYardDog } from './yardDog.js';

const flat2 = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
const V = ([x, z]) => new THREE.Vector3(x, 0, z);
// The HUD bars watch the guards that matter: awake, not asleep / drinking / already on your case (stealthBars.js).
const WATCHING = ['patrol', 'smoke', 'suspicious', 'investigate', 'join', 'cordon', 'assist', 'search', 'doorwatch'];
const SNAP_EVERY = 1 / 12;

/**
 * ctx: scene, camera, player, isPlaying, here() (am I in this depot), failRaid, carrying() (is my bag not empty), colliders,
 * groundAt, officeBlock (officeBlock.js), station ({ hut, tower }), alarm (officeBlock.alarm), car and spawn (where you arrive).
 */
export function createDepot2Guards({ scene, camera, player, isPlaying, here, failRaid, carrying, colliders, extraSight, groundAt, officeBlock, station, alarm, car, spawn }) {
  const { hut, tower } = station;
  const { office } = officeBlock;
  const query = DEBUG ? new URLSearchParams(location.search) : null;
  const hutForce = query?.get('hut') ?? null;          // ?debug&scene=depot&hut=asleep|vodka|none forces tonight's roll
  const dogsForce = query?.get('dogs') ?? null;        // &dogs=all|none|one

  // ---- the hut's kennel, the yard dog's props (their colliders must exist before the obstacles are sorted) ----
  const K = HUT.kennel;
  const kennel = createKennel();
  kennel.position.set(P.guardHut.x + K.dx, 0, P.guardHut.z + K.dz);
  kennel.rotation.y = K.turn;
  scene.add(kennel);
  colliders.push(new THREE.Box3(new THREE.Vector3(kennel.position.x - 0.75, 0, kennel.position.z - 0.75), new THREE.Vector3(kennel.position.x + 0.75, 1.3, kennel.position.z + 0.75)));

  // Who is "me" for the multiplayer pieces: set below once the net helper exists.
  let net = null;
  const mirroring = () => net?.mirroring() ?? false;
  let gp = null;   // the player-side logic (guardsPlayer.js), made once the posts exist
  const dog = createYardDog({
    scene, colliders,
    hooks: {
      onBark: (at) => { if (here() && !mirroring()) barkHeard(at); },
      onBite: (d, from, p) => (gp.isMe(p.id) ? gp.hit(d, from, 'dog') : net.hitFriend(p.id, d, from)),
    },
  });

  // ---- what the guards see of the map ----
  const world = createGuardWorld({ colliders, extraSight, hut, tower, officeBlock, groundAt });
  const { navGraph, sightGrid, blockerGrid } = world;
  dog.sight = sightGrid;
  const officeNav = createOfficeNav(office);
  const hutNav = createHutNav(hut);
  const beamBlockers = colliders.filter((b) => !b.isEmpty());
  const hiding = createHiding({ camera, player, isPlaying });
  hiding.setItems([...office.spots, ...tower.spots]);   // the office wardrobes (#295) and the boiler in the water tower

  // ---- the two guards ----
  const posts = [];
  const guardSounds = [];
  gp = createGuardPlayer({ scene, camera, player, isPlaying, failRaid, posts, dog, mirroring });
  const hud = gp.hud;
  const startFor = (route) => (CREW.startFarFrom
    ? route.reduce((best, p, i) => (p.distanceTo(spawn.position) > route[best].distanceTo(spawn.position) ? i : best), 0) : 0);
  const hearsLine = (post, line) => canHearLine(line, flat2(post.guard.position, camera.position));
  const sayHere = (i, line, to) => { posts[i].bubble.say(line); guardSounds[i].say(line); if (to === myNetId() && hearsLine(posts[i], line)) hud.say(line); };
  const makePost = (variant, route) => {
    const index = guardSounds.length;
    const routed = {};
    const post = new GuardPost({
      scene,
      onSay: (line) => {
        if (here()) {
          post.bubble.say(line);
          guardSounds[index].say(line);
          if (gp.isMe(post.targetId) && hearsLine(post, line)) hud.say(line);   // subtitles only when he means you AND is within speech range
        }
        net?.say(index, line, post.targetId);
      },
      onPrompt: (text) => routed.onPrompt?.(text),
      onCaught: () => routed.onCaught?.(),
      onNoise: (n) => routed.onNoise?.(n),
      onHit: (d, from, source, by) => routed.onHit?.(d, from, source, by),
      variant, crew: posts, waypoints: route, startIndex: startFor(route),
      blockers: world.blockers,   // crates, benches, posts: they block his eyes, never the dog's nose
    });
    Object.assign(routed, gp.forTarget(post));
    post.bubble = createSpeechBubble(post.guard);
    post.mark = createAwarenessMark(post.guard);
    guardSounds.push(createGuardSounds(post, scene));
    return post;
  };
  posts.push(makePost('kaban', ROUTES.yards.map(V)), makePost('suchar', ROUTES.tracks.map(V)));
  for (const p of posts) {
    p.navGraph = navGraph; p.nav = world.nav; p.sightBoxes = sightGrid; p.blockerGrid = blockerGrid;
    p.interiors = [officeNav, hutNav];
    p.rooms = [officeNav.room];
    p.office = officeNav;
    p.openDoor = (gate, at) => gate.doors.forEach((d) => officeBlock.doors.guardOpen(d, at.x, at.z));
    p.exitAt = car.position;                       // the cut-off tactic (guardTactics.js) runs between you and the car
    p.searchSpots = [...office.spots, ...tower.spots];
    p.beamBlockers = beamBlockers;
    p.carrying = () => gp.isMe(p.targetId) && carrying();
    p.heightSources = [...world.heightSources, officeNav.floorAt];
    p.roughSources = world.roughSources;
    p.hut = hut;
  }

  // ---- the railway worker by the goods train, the signalman ----
  const workerHeight = (x, z) => { let h = 0; for (const f of posts[0].heightSources) { const v = f(x, z); if (v !== null && v !== undefined && v > h) h = v; } return h; };
  const spots = [];
  for (const cx of WORKER.wagonX) for (const sx of [-1, 1]) for (const sz of [-1, 1]) spots.push({ x: cx + sx * WORKER.spotDX, z: WORKER.trackZ + sz * WORKER.spotDZ, fx: cx, fz: WORKER.trackZ });
  const worker = createRailWorker({ scene, navGraph, heightAt: workerHeight, blockers: blockerGrid, sightBoxes: sightGrid, guards: () => posts, hutDoor: hut.door, spots, bushStand: WORKER.bushStand });
  const signalman = createSignalman({ scene, sightBoxes: sightGrid, blockers: blockerGrid, guards: () => posts });

  // ---- thinking levels, the debug counter ----
  const aiDebug = DEBUG ? createAiDebug({ scene, posts, bottom: 44 }) : null;
  const ai = createAiLevels({ posts, debug: aiDebug, clockRoutes: true });
  aiDebug?.checkGrids({ sightGrid, blockerGrid });
  aiDebug?.log(`depot2 map: ${JSON.stringify(world.stats)}; nav graph ${navGraph.nodes.length} nodes, ${navGraph.edges} links, built in ${navGraph.buildMs.toFixed(0)} ms`);

  // ---- a bark: calm guards within hearing range come to look at where it came from (one at a time is plenty, the nearest two) ----
  // Somebody sitting in the hut (vodka, asleep) hears it only from half that far (walls, the TV, the sleep).
  function barkHeard(at) {
    window.dispatchEvent(new CustomEvent('raid:noise', { detail: { kind: 'bark', at } }));   // the music reacts, like to any noise
    const range = (p) => (p.rest ? YARD_DOG.barkHeardBy * 0.5 : YARD_DOG.barkHeardBy);
    const near = posts.filter((p) => ['patrol', 'smoke', 'drink', 'vodka', 'asleep'].includes(p.state) && flat2(p.guard.position, at) <= range(p));
    near.sort((a, b) => flat2(a.guard.position, at) - flat2(b.guard.position, at));
    for (const p of near.slice(0, 2)) p.reportTheft(new THREE.Vector3(at.x, 0, at.z), 'dogCheck');
  }

  // ---- start of a raid / the hut / the dogs ----
  const rollDogs = () => posts.forEach((p, i) => p.setHasDog(
    dogsForce === 'all' ? true : dogsForce === 'none' ? false : dogsForce === 'one' ? i === 0 : Math.random() < GUARD_TUNING.dogChance));
  function placeGuards() {
    posts.forEach((p, i) => { p.follow = null; p.buddy = null; p.spawnAt = null; p.startIndex = startFor(p.waypoints); });
    for (const p of posts) p.reset();
    rollDogs();
    // Some nights both are in the hut (vodka) or one sleeps there (HUT_TUNING); the rest of the nights both are out.
    rollHutEvent(posts, hut, hutForce ?? (Math.random() < CREW.hutChance ? null : 'none'));
  }
  const resetAll = () => { ai.reset(); if (myRole() !== 'guest') placeGuards(); worker.reset(); signalman.reset(); dog.reset(); };
  placeGuards();

  // ---- the HUD bars watch the people that matter ----
  setWatchers('depot', () => (here() ? [
    ...posts.filter((p) => WATCHING.includes(p.state)).map((p) => p.watcher()),
    ...(worker.state === 'pee' ? [] : [worker.eyes.watcher()]),
    signalman.watcher(), dog.watcher(),
  ].filter(Boolean) : []));

  // ---- events: a theft seen by the worker, noises for the guards' thinking levels ----
  const feet = () => new THREE.Vector3(camera.position.x, 0, camera.position.z);
  window.addEventListener('raid:took', () => { if (here() && !mirroring()) worker.onTook(feet()); });
  window.addEventListener('raid:noise', (e) => { if (here() && !mirroring()) worker.onNoise(e.detail?.kind, e.detail?.at ?? feet(), e.detail?.scale); });
  window.addEventListener('raid:noise', (e) => { if (here() && !mirroring()) ai.noise(e.detail?.kind, e.detail?.at ?? feet()); });
  // Something loud right next to a paid-off guard ends the deal for the one who made it (#248).
  window.addEventListener('raid:noise', (e) => {
    if (!here() || mirroring() || !GUARD_TUNING.protectLoudKinds.includes(e.detail?.kind)) return;
    const at = e.detail?.at ?? feet();
    for (const p of posts) if (flat2(p.guard.position, at) < GUARD_TUNING.protectBreakDist) p.breakProtection(isOnline() ? myNetId() : null);
  });

  // ---- the office alarm (place.alarm, alarm.js): a ring round the office, the nearest guard searches inside (#295) ----
  const works = P.worksFence;
  function startCordon() {
    const pts = ringPoints(posts.length, world.nav, office.navBox, { x0: works.x0, x1: works.x1, z0: works.z0, z1: works.z1 }, office.frame);
    const pick = assignRing(posts.map((p) => p.guard.position), pts);
    const door = office.entrance;
    const nearest = posts.reduce((a, b) => (a.guard.position.distanceTo(door) <= b.guard.position.distanceTo(door) ? a : b));
    const mid = office.frame.toWorld(-1, 1);   // the middle of the ground floor is where he starts looking
    const inside = new THREE.Vector3(mid.x, 1.0, mid.z);
    posts.forEach((p, i) => p.startCordon(pts[pick[i]].point, pts[pick[i]].face, p === nearest, p === nearest ? inside : null));
  }
  alarm.onRing(() => { if (here() && !mirroring()) startCordon(); });
  alarm.onRelease(() => { if (!mirroring()) posts.forEach((p) => p.endCordon()); });

  // ---- who is in the depot, as the guards see them ----
  function playersHere() {
    const list = [];
    if (here()) list.push({ id: isOnline() ? myNetId() : null, position: camera.position, moving: player.isMoving(), running: player.isRunning(), noise: currentNoise(), vis: currentVisibility(), hidden: currentHidden(), points: currentBodyPoints() ?? undefined });
    if (myRole() === 'host') {
      const now = performance.now();
      for (const f of friendList()) {
        if (f.place !== 'depot' || now - f.seen > NET.forgetAfter * 1000) continue;
        const h = f.prone ? 0.35 : f.crouch ? 1.05 : 1.7;
        const at = (up) => new THREE.Vector3(f.x, f.y + up, f.z);
        const points = f.prone ? [at(h), at(0.3), at(0.25)] : [at(h), at(h * 0.72), at(0.45)];
        list.push({ id: f.id, position: points[0], points, moving: f.moving, running: f.running, noise: f.noise, vis: f.vis, hidden: f.hide ? 1 : undefined });
      }
    }
    return list;
  }
  // The one he is already busy with, else the nearest.
  function targetFor(post, players) {
    const busy = ['close', 'shakedown', 'beat', 'release', 'chase', 'bribed', 'approach', 'aim', 'investigate', 'search', 'doorwatch'].includes(post.state);
    const current = busy && players.find((p) => p.id === post.targetId);
    if (current) return current;
    return players.reduce((a, b) => (flat2(a.position, post.guard.position) <= flat2(b.position, post.guard.position) ? a : b));
  }

  // ---- one step of everybody (alone, or as the host for all) ----
  let occupied = false;
  let protectSend = 0;
  const bubbleMark = (key, obj, level, up = 2.7) => aiDebug?.markAt(key, obj.position, up, level);
  function simulate(dt) {
    const players = playersHere();
    if (players.length === 0) {
      if (occupied) { occupied = false; resetAll(); }   // the depot is empty again: everybody back to their posts
      return false;
    }
    occupied = true;
    aiDebug?.begin();
    ai.run(dt, players, targetFor);   // every guard once, as hard as his distance and state call for (aiLevels.js)
    protectSend -= dt;
    for (const pl of players) {
      const left = Math.max(0, ...posts.map((p) => p.protectLeft(pl.id)));
      if (here() && (pl.id === (isOnline() ? myNetId() : null))) hud.protect(left);
      else if (pl.id && protectSend <= 0) net.protect(pl.id, left);
    }
    if (protectSend <= 0) protectSend = 0.5;
    // The worker sees 12 m: beyond WORKER.senseRange he looks at nobody (his walking goes on).
    const w = players.reduce((a, b) => (flat2(a.position, worker.group.position) <= flat2(b.position, worker.group.position) ? a : b));
    const wd = flat2(w.position, worker.group.position);
    worker.update(dt, wd <= WORKER.senseRange ? w : null);
    signalman.update(dt, players);
    dog.update(dt, players);
    if (aiDebug) {
      bubbleMark('worker', worker.group, wd <= WORKER.senseRange ? 0 : 2, 2.3);
      bubbleMark('signalman', signalman.model, signalman.level, 1.9);
      bubbleMark('dog', dog.dog, dog.level, 1.2);
    }
    aiDebug?.end();
    net.host(dt);
    return true;
  }

  net = installGuardNet({ posts, worker, signalman, dog, gp, simulate, here, hud, sayHere });

  const hutSounds = createHutSounds(hut, scene);
  const api = {
    posts, worker, signalman, dog, ai, hut, world, gp,
    /** Every frame while the player is in the depot. */
    update(dt) {
      gp.update(dt);
      hiding.update();
      const me = { position: camera.position, moving: player.isMoving(), running: player.isRunning() };
      if (net.mirroring() && net.snaps) net.apply(dt);   // a friend: the host's guards, worker, signalman and dog
      else simulate(dt);                                 // alone or the host
      posts.forEach((p, i) => {
        guardSounds[i].update(dt, me);
        p.bubble.update(dt, camera);
        p.mark.update(p.awareness, HOSTILE_STATES.includes(p.state) || p.state === 'search' || p.state === 'doorwatch', SPOT.markFrom);
      });
      worker.tick(dt, camera);
      signalman.tick(dt, camera);
      net.after(dt);
      const mood = hutMood(posts);    // from the guards' states, so friends see the same hut
      hut.setMood(mood);
      hut.update(dt);
      hutSounds.update(dt, mood);
    },
    /** A new raid: everybody back to their posts with a fresh roll. */
    onEnter() { occupied = false; resetAll(); },
    onLeave() {
      gp.leave();
      hiding.reset();
      for (const g of guardSounds) g.stop();
      worker.stop(); signalman.stop(); dog.stop(); hutSounds.stop();
      for (const p of posts) { p.bubble.hide(); p.mark.hide(); }
      // With friends still here the host's background loop resets them once the depot empties.
      const friendsHere = myRole() === 'host' && friendList().some((f) => f.place === 'depot');
      if (!friendsHere && !net.mirroring()) { resetAll(); occupied = false; }
    },
  };
  return api;
}
