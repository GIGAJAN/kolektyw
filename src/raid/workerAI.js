// The railway worker in the depot raid (docs/NPC_RAILWAY_WORKER.md): he walks between the wagons and looks at their
// wheels, takes a pee break at the grove now and then, and if he SEES you take scrap he shouts and hurries to the
// nearest guard to tell him (guard.reportTheft). He never chases or touches you. Every seen theft is a new report.
// Walking uses the guards' nav graph (navGraph.js). The host simulates; friends only draw him (snapshot/applySnapshot).
import * as THREE from 'three';
import { createWorker, setWorkerPose, animateWorker, setWorkerHead, workerHeadYaw } from './workerModel.js';
import { createWorkerEyes } from './workerSight.js';
import { createWorkerSounds } from './sounds/workerSounds.js';
import { createSpeechBubble } from './guardBubble.js';
import { followPath } from './navGraph.js';
import { WAGONS } from './depotWagons.js';
import { WORKER_LOOK as L } from '../data/workerSight.js';
import { WORKER_TUNING as T, rollWorkerName } from '../data/railWorker.js';

const between = ([a, b]) => a + Math.random() * (b - a);
const shuffle = (a) => { for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };
const flat = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
const _v = new THREE.Vector3();

const LINES = {
  alarm: { ru: 'Эй! Охрана!', pl: 'Hej! Ochrona!', state: 'chase' },                  // 'chase' = a shout: carries further
  tell: { ru: 'Эй, там металл тащат!', pl: 'Panie, tam kradną złom!', state: 'suspicious' },
};

/**
 * guards: () => the GuardPost list. hutDoor: { in, out } world points of the guards' hut doorway.
 * blockers / sightBoxes: the same as the guards get (his eyes). heightAt(x, z): ground height under a point.
 */
export function createRailWorker({ scene, navGraph, heightAt, blockers = [], sightBoxes = null, guards = () => [], hutDoor = null, seed = null }) {
  const root = new THREE.Group();          // his place and heading; the model (swapped each raid) hangs in it
  scene.add(root);
  const eyes = createWorkerEyes({ blockers, sightBoxes });
  let model = null, sounds = null, bubble = null, curSeed = null;
  let name = null;

  function build(newSeed) {
    if (model) { sounds?.stop(); bubble?.hide(); root.remove(model); model.traverse((o) => { o.geometry?.dispose?.(); }); }
    curSeed = newSeed;
    model = createWorker(newSeed);
    root.add(model);
    sounds = createWorkerSounds(model, scene);
    bubble = createSpeechBubble(model);
    name = rollWorkerName();
    api.name = name;
  }

  const w = {
    state: 'work', phase: 'walk', t: 0, dur: 0,
    spots: [], spotIdx: -1, pathSt: {}, peeIn: 0, walkT: 0,
    guard: null, spot: new THREE.Vector3(), hutWait: 0, moving: false, hurrying: false, pose: 'idle', peeLeft: 0,
    head: 0, headTarget: 0, glanceIn: 0, glanceLeft: 0, aroundIn: 0, around: null,   // where his head points, glances, look-arounds
  };

  const api = {
    group: root, eyes, name: null,
    get state() { return w.state; },
    get pose() { return w.pose; },
    get seed() { return curSeed; },
    get sounds() { return sounds; },
    get bubble() { return bubble; },
  };

  function pickSpots() {
    const all = [];
    for (const wag of WAGONS) for (const sx of [-1, 1]) for (const sz of [-1, 1]) all.push({ x: sx * T.spotX, z: wag.z + sz * T.spotDZ, wz: wag.z, side: sx });
    w.spots = shuffle(all).slice(0, T.spotsPerRaid);
  }
  const setPos = (x, z) => { root.position.set(x, heightAt(x, z), z); };
  function turnTo(yaw, dt, rate = 4) {
    const d = Math.atan2(Math.sin(yaw - root.rotation.y), Math.cos(yaw - root.rotation.y));
    root.rotation.y += Math.min(Math.abs(d), rate * dt) * Math.sign(d);
    return Math.abs(d) < 0.06;
  }
  // One step towards `to` along the nav graph. Returns true once he is there.
  function walk(to, speed, dt, now) {
    const p = root.position;
    const wp = followPath(navGraph, w.pathSt, p, to, now);
    w.walkT += dt;
    const left = flat(p, to);
    if (left < 0.3 || w.walkT > T.walkTimeout) return true;
    const dx = wp.x - p.x, dz = wp.z - p.z, d = Math.hypot(dx, dz);
    if (d > 0.05) {
      turnTo(Math.atan2(dx, dz), dt, 5);
      const step = Math.min(d, speed * dt);
      setPos(p.x + (dx / d) * step, p.z + (dz / d) * step);
      w.moving = true;
    } else if (wp === to || flat(wp, to) < 0.4) return true;
    return false;
  }
  // Head toward a point (a noise): relative to the body, limited to what a neck can do.
  function lookAt(look) {
    const rel = Math.atan2(Math.sin(Math.atan2(look.x - root.position.x, look.z - root.position.z) - root.rotation.y), Math.cos(Math.atan2(look.x - root.position.x, look.z - root.position.z) - root.rotation.y));
    w.headTarget = Math.max(-1.45, Math.min(1.45, rel));
  }
  const startWalk = () => { w.walkT = 0; w.pathSt = {}; };
  const setState = (s) => { w.state = s; w.t = 0; };

  function nextSpot() {
    w.spotIdx = (w.spotIdx + 1 + Math.floor(Math.random() * 2)) % w.spots.length;
    w.phase = 'walk';
    startWalk();
    setState('work');
  }
  function goPee() { startWalk(); setState('toPee'); }

  // The guard to tell: the nearest one who is not already on your case, and out in the yard (not inside the hut/office).
  function pickGuard() {
    let best = null, bd = Infinity;
    for (const g of guards()) {
      if (g.isHostile() || g.state === 'cordon') continue;
      if (g.allRooms().some((rm) => rm.inside(g.guard.position, 0.3))) continue;
      const d = flat(g.guard.position, root.position);
      if (d < bd) { bd = d; best = g; }
    }
    return best;
  }
  // A guard in the hut (asleep, drinking): reachable from its door.
  function guardAtHut() {
    if (!hutDoor) return null;
    return guards().find((g) => !g.isHostile() && g.state !== 'cordon' && flat(g.guard.position, hutDoor.out) < 7) ?? null;
  }
  const theftAt = () => eyes.theftSpot ?? eyes.lastPlayerPos;

  function triggerAlarm() {
    if (w.state === 'pee') return;
    if (w.state === 'alarm' || w.state === 'report' || w.state === 'tell') {
      w.spot.copy(theftAt());                 // another theft while on the way: report the newest spot
      if (w.state === 'tell' && w.guard) { w.guard.reportTheft(w.spot); }   // already telling: the guard hears the new one too
      return;
    }
    w.spot.copy(theftAt());
    setState('alarm');
    sounds?.say('alarm');
    bubble?.say(LINES.alarm);
  }

  // Seen: report. Not seen but close by: he hears it and turns to look; if he then becomes sure of you, the eyes flag it (update).
  api.onTook = (at) => { if (eyes.noticeTheft(at)) triggerAlarm(); else eyes.hearTook(at); };
  api.onNoise = (kind, at) => {
    if (kind === 'grinder') { if (eyes.noticeTheft(at)) triggerAlarm(); return; }
    eyes.hearNoise(kind, at);
  };

  api.reset = (newSeed = Math.floor(Math.random() * 2 ** 31)) => {
    build(newSeed);
    pickSpots();
    w.spotIdx = -1; w.guard = null; w.hutWait = 0; w.moving = false; w.pose = 'idle';
    w.peeIn = between(T.peeFirst);
    w.head = 0; w.headTarget = 0; w.glanceIn = between(L.glanceEvery); w.glanceLeft = 0; w.aroundIn = between(L.aroundEvery); w.around = null;
    eyes.pending = null; eyes.lateTheft = false;
    eyes.awareness = 0; eyes.sinceSure = Infinity; eyes.lookToward = null; eyes.theftSpot = null; eyes.heardAt = null;
    const s = w.spots[0];
    root.rotation.y = 0;
    setPos(s.x, s.z + (s.z > s.wz ? 1.5 : -1.5));   // starts near his first spot, not at the origin
    nextSpot();
  };

  /** Runs the host / a solo player. `player`: the nearest player in the guards' shape, or null. */
  api.update = (dt, player) => {
    const now = performance.now() / 1000;
    w.moving = false;
    w.hurrying = false;
    w.peeLeft = 0;
    w.t += dt;
    let pose = 'idle';
    const look = eyes.lookToward;
    switch (w.state) {
      case 'work': {
        w.peeIn -= dt;
        const s = w.spots[w.spotIdx];
        if (look) { turnTo(Math.atan2(look.x - root.position.x, look.z - root.position.z), dt, 2); lookAt(look); break; }   // he stops and looks at the noise
        w.aroundIn -= dt;
        if (w.around) {                      // straightened up, looking round the yard
          const a = w.around;
          a.elapsed += dt;
          pose = 'idle';
          if (!a.turned) a.turned = turnTo(a.yaw, dt, L.aroundBodySpeed);
          else { a.hold -= dt; w.headTarget = Math.sin(a.hold * 2.2) * L.headScan; }
          w.dur += dt;                       // the inspection does not run out while he looks round
          if (a.hold <= 0 || a.elapsed > L.aroundMax) { w.around = null; w.aroundIn = between(L.aroundEvery); }
          break;
        }
        if (w.phase === 'walk') {
          if (walk(_v.set(s.x, 0, s.z), T.amble, dt, now)) { w.phase = 'inspect'; w.t = 0; w.dur = between(T.inspectLasts); }
        } else {
          pose = 'inspect';
          turnTo(Math.atan2(0 - root.position.x, s.wz - root.position.z), dt, 3);   // faces the wagon
          if (w.aroundIn <= 0) {
            const sign = Math.random() < 0.5 ? -1 : 1;
            w.around = { yaw: root.rotation.y + sign * between(L.aroundAngle) * Math.PI / 180, turned: false, hold: between(L.aroundHold), elapsed: 0 };
            w.headTarget = 0; w.glanceLeft = 0;
            break;
          }
          if (w.t > w.dur) { if (w.peeIn <= 0) goPee(); else nextSpot(); }
        }
        break;
      }
      case 'toPee': {
        if (look) { turnTo(Math.atan2(look.x - root.position.x, look.z - root.position.z), dt, 2); lookAt(look); break; }
        if (walk(_v.set(T.bushStand.x, 0, T.bushStand.z), T.amble, dt, now)) { setState('pee'); w.dur = between(T.peeLasts); }
        break;
      }
      case 'pee': {
        pose = 'pee';
        turnTo(T.bushStand.yaw, dt, 3);
        w.peeLeft = Math.max(0, w.dur - w.t);
        if (w.t > w.dur) { w.peeIn = between(T.peeEvery); nextSpot(); }
        break;
      }
      case 'alarm': {
        pose = 'alarm';
        turnTo(Math.atan2(w.spot.x - root.position.x, w.spot.z - root.position.z), dt, 6);   // points at the player
        if (w.t > T.alarmFor) { w.guard = null; w.hutWait = 0; startWalk(); setState('report'); }
        break;
      }
      case 'report': {
        w.hurrying = true;
        let g = pickGuard();
        w.guard = g;
        let goal = g ? g.guard.position : hutDoor?.out;
        if (!goal) { nextSpot(); break; }
        const near = g ? flat(g.guard.position, root.position) < T.reportRange : (hutDoor && flat(hutDoor.out, root.position) < 1.5);
        if (near) {
          if (!g) g = w.guard = guardAtHut();
          if (g) {
            g.reportTheft(w.spot);
            bubble?.say(LINES.tell);
            setState('tell');
            break;
          }
          // At the door and nobody free: wait for the first one who is.
          w.hutWait += dt; w.hurrying = false;
          if (w.hutWait > T.hutWaitMax) nextSpot();
          break;
        }
        walk(_v.set(goal.x, 0, goal.z), T.hurry, dt, now);
        break;
      }
      case 'tell': {
        pose = 'alarm';
        if (w.guard) turnTo(Math.atan2(w.guard.guard.position.x - root.position.x, w.guard.guard.position.z - root.position.z), dt, 5);
        if (w.t > T.tellFor) nextSpot();
        break;
      }
    }
    if (w.moving) pose = 'idle';
    w.pose = pose;
    // Head: glances sideways every few seconds while he works or walks; straight ahead in every other state.
    if (w.state === 'work' && !look && !w.around) {
      if (w.glanceLeft > 0) { w.glanceLeft -= dt; if (w.glanceLeft <= 0) { w.headTarget = 0; w.glanceIn = between(L.glanceEvery); } }
      else { w.glanceIn -= dt; if (w.glanceIn <= 0) { w.headTarget = (Math.random() < 0.5 ? -1 : 1) * between(L.glanceAngle) * Math.PI / 180; w.glanceLeft = between(L.glanceHold); } }
    } else if (w.state !== 'work' && !look) { w.headTarget = 0; w.glanceLeft = 0; }
    else if (!look && !w.around) w.headTarget = 0;
    const dh = w.headTarget - w.head;
    w.head += Math.min(Math.abs(dh), L.headSpeed * dt) * Math.sign(dh);
    setWorkerHead(model, w.head);
    setWorkerPose(model, pose);
    animateWorker(model, dt, w.moving, w.hurrying ? T.hurry / T.amble : 1);
    eyes.update(dt, root, w.state === 'pee' ? 'pee' : w.state, player ?? null, workerHeadYaw(model));
    if (eyes.takeLateTheft()) triggerAlarm();   // he heard a pickup next to him, turned, and now is sure it was you
  };

  // Friends: a few numbers each tick, the host's worker drawn from them.
  api.snapshot = () => ({ x: +root.position.x.toFixed(2), z: +root.position.z.toFixed(2), r: +root.rotation.y.toFixed(2), p: w.pose, m: w.moving ? 1 : 0, h: w.hurrying ? 1 : 0, s: curSeed, st: w.state, pl: +w.peeLeft.toFixed(1), hy: +w.head.toFixed(2) });   // hy: head turn, so friends see him glance
  api.applySnapshot = (snap, dt) => {
    if (!snap) return;
    if (snap.s !== curSeed) build(snap.s);
    root.rotation.y = snap.r;
    setPos(snap.x, snap.z);
    w.state = snap.st; w.moving = !!snap.m; w.hurrying = !!snap.h; w.pose = snap.p; w.peeLeft = snap.pl ?? 0;
    setWorkerHead(model, snap.hy ?? 0);
    setWorkerPose(model, snap.p);
    animateWorker(model, dt, w.moving, w.hurrying ? T.hurry / T.amble : 1);
  };

  /** Sounds and the speech bubble: every frame, also on a friend's computer. */
  api.tick = (dt, camera) => {
    sounds?.update(dt, { state: w.pose, moving: w.moving, hurrying: w.hurrying, peeLeft: w.state === 'pee' ? w.peeLeft : undefined });
    bubble?.update(dt, camera);
  };

  api.stop = () => { sounds?.stop(); bubble?.hide(); };

  // Test hooks (?debug): force things without waiting minutes.
  api.debug = {
    teleport: (x, z, yaw) => { setPos(x, z); if (yaw !== undefined) root.rotation.y = yaw; startWalk(); },
    pee: () => { w.peeIn = 0; if (w.state === 'work') goPee(); },
    peeNow: () => { setPos(T.bushStand.x, T.bushStand.z); root.rotation.y = T.bushStand.yaw; setState('pee'); w.dur = 30; },
    work: () => nextSpot(),
    get info() { return { state: w.state, phase: w.phase, pose: w.pose, spot: w.spots[w.spotIdx], guard: w.guard?.variant, x: root.position.x, z: root.position.z }; },
  };

  api.reset(seed ?? undefined);
  return api;
}
