// The dog on the running chain in the rolling-stock graveyard (#314, 3b). A wire hangs between two posts (~28 m); a ring
// slides on it and the dog is on a chain from the ring, so he can run the length of the wire and reach a couple of metres to
// either side. Nobody leads him. He lies by his kennel; his nose and ears (the same maths as the guards': detection.js) wake
// him; he growls, then barks, runs along the wire to the nearest spot to you and bites if you are within reach.
// A loud bark is a noise event: guards within hearing range come to look (guards.js hooks onBark). A sausage (G) makes him forget you.
//   lie -> alert (growls, stands) -> bark (runs along the wire, barks, bites in reach) -> back to lie when he has lost you
//   any -> distracted (a sausage in reach: eats it) -> back to lie
import * as THREE from 'three';
import { createDog, animateDog } from '../dogModel.js';
import { createKennel } from '../dogKennel.js';
import { mat } from './kit.js';
import { attachSound, playBuffer, isAudioReady } from '../../audio/audio.js';
import { RAID_SOUNDS } from '../../data/raidSounds.js';
import { raidBuffer } from '../sounds/raidSounds.js';
import { hearThreshold, hearingMargin } from '../detection.js';
import { sightKind, SIGHT } from '../navObstacles.js';
import { HEARING, GLASS } from '../../data/stealth.js';
import { YARD_DOG as Y, THINKING } from '../../data/depot2Guards.js';
import { BUILD_COLORS as C } from '../../data/depot2.js';

const S = RAID_SOUNDS.dog;
const MODES = ['lie', 'alert', 'bark', 'distracted', 'return'];
const flat = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
const COLLAR = 0.55;                      // m: the dog's collar above the ground
// Horizontal reach of the chain from the wire: its length is the hypotenuse (wire height - collar height up).
const REACH = Math.sqrt(Y.chain * Y.chain - (Y.wire.height - COLLAR) ** 2);

export function createYardDog({ scene, colliders, hooks = {} }) {
  const W = Y.wire;
  const group = new THREE.Group();
  group.name = 'yardDog';
  scene.add(group);

  // ---- props: two posts, the wire, the ring, the kennel ----
  const post = (x) => {
    const m = new THREE.Mesh(new THREE.BoxGeometry(0.18, W.height + 0.3, 0.18), mat(C.wood));
    m.position.set(x, (W.height + 0.3) / 2, W.z);
    m.castShadow = true;
    group.add(m);
    colliders.push(new THREE.Box3(new THREE.Vector3(x - 0.09, 0, W.z - 0.09), new THREE.Vector3(x + 0.09, W.height + 0.3, W.z + 0.09)));
  };
  post(W.x0); post(W.x1);
  const wire = new THREE.Mesh(new THREE.BoxGeometry(W.x1 - W.x0, 0.025, 0.025), mat(C.rail));
  wire.position.set((W.x0 + W.x1) / 2, W.height, W.z);
  group.add(wire);
  const ring = new THREE.Mesh(new THREE.BoxGeometry(0.1, 0.1, 0.1), mat(C.steel));
  group.add(ring);
  const kennel = createKennel();
  kennel.position.set(Y.kennel.x, 0, Y.kennel.z);
  kennel.rotation.y = Y.kennel.turn;
  group.add(kennel);
  colliders.push(new THREE.Box3(new THREE.Vector3(Y.kennel.x - 0.75, 0, Y.kennel.z - 0.75), new THREE.Vector3(Y.kennel.x + 0.75, 1.3, Y.kennel.z + 0.75)));

  // ---- the dog and his chain ----
  const dog = createDog();
  group.add(dog);
  const chainGeo = new THREE.BufferGeometry();
  chainGeo.setAttribute('position', new THREE.BufferAttribute(new Float32Array(9), 3));
  const chain = new THREE.Line(chainGeo, new THREE.LineBasicMaterial({ color: 0x6b6252 }));
  chain.frustumCulled = false;
  group.add(chain);

  const lieAt = new THREE.Vector3(Y.kennel.x, 0, Y.kennel.z + 1.6);   // in front of the kennel's hole, on the wire's side
  const sausage = new THREE.Vector3();
  const st = { mode: 'lie', t: 0, lost: 0, barkIn: 0, biteIn: 0, eat: 0, acc: 0, level: 0, moving: false, anim: 'lie', targetPos: new THREE.Vector3() };
  let sound = null;

  // Where the chain lets him go: the nearest point to (x, z) inside the reach of the wire.
  function reachPoint(x, z, out) {
    const cx = Math.min(W.x1, Math.max(W.x0, x));
    const dx = x - cx, dz = z - W.z, r = Math.hypot(dx, dz);
    if (r > REACH) { x = cx + (dx / r) * REACH; z = W.z + (dz / r) * REACH; }
    return out.set(x, 0, z);
  }
  /** Is this spot within his chain's reach (+ margin)? */
  const inReach = (p, margin = 0) => {
    const cx = Math.min(W.x1, Math.max(W.x0, p.x));
    return Math.hypot(p.x - cx, p.z - W.z) <= REACH + margin;
  };

  function drawChain() {
    const a = chainGeo.attributes.position.array;
    const rx = Math.min(W.x1, Math.max(W.x0, dog.position.x));
    ring.position.set(rx, W.height, W.z);
    const cy = COLLAR + dog.position.y, mx = (rx + dog.position.x) / 2, mz = (W.z + dog.position.z) / 2;
    a[0] = rx; a[1] = W.height; a[2] = W.z;
    a[3] = mx; a[4] = Math.min(W.height, cy) - 0.35; a[5] = mz;           // the chain sags in the middle
    a[6] = dog.position.x; a[7] = cy; a[8] = dog.position.z;
    chainGeo.attributes.position.needsUpdate = true;
  }

  function face(to, dt, rate = 7) {
    const want = Math.atan2(to.x - dog.position.x, to.z - dog.position.z) + Math.PI;   // the dog model faces -z
    const d = Math.atan2(Math.sin(want - dog.rotation.y), Math.cos(want - dog.rotation.y));
    dog.rotation.y += d * Math.min(1, rate * dt);
  }
  function runTo(goal, speed, dt) {
    const d = flat(dog.position, goal);
    if (d < 0.15) return false;
    const step = Math.min(d, speed * dt);
    dog.position.x += ((goal.x - dog.position.x) / d) * step;
    dog.position.z += ((goal.z - dog.position.z) / d) * step;
    face(goal, dt, 12);
    return true;
  }

  // ---- senses ----
  // How much the things in the way dull his hearing (a wagon a little, a building a lot), as the guards' muffleTo.
  function muffle(p) {
    if (!api.sight) return 1;
    const k = sightKind(dog.position, p, api.sight);
    return k === SIGHT.wall ? HEARING.building : k === SIGHT.big ? HEARING.bigThing : k === SIGHT.glass ? GLASS.sound : 1;
  }
  const sleeping = () => st.mode === 'lie';
  function notices(p) {
    const f = sleeping() ? Y.sleepingFactor : 1;
    const d = flat(dog.position, p.position);
    if (d < Y.smell * f) return true;                                      // his nose does not need a line of sight
    const level = 100 * (p.noise ?? (!p.moving ? 0 : p.running ? 1 : 0.5));
    if (level <= 0) return false;
    const thr = hearThreshold(Y.hearRunning * f);
    if (hearingMargin(level, d, thr) < 1) return false;                    // too quiet even in the open: skip the muffling test
    return hearingMargin(level, d, thr, muffle(p.position)) >= 1;
  }

  function init() {
    if (sound) return true;
    if (!isAudioReady()) return false;
    sound = attachSound(dog, scene, { refDistance: S.refDistance + 3 });   // a big bark across the yard
    return true;
  }
  function barkNow() {
    if (init()) playBuffer(sound, raidBuffer('bark'), { volume: S.barkVolume, rate: 0.85 + Math.random() * 0.15 });
    hooks.onBark?.(dog.position);
  }

  function setMode(m) { st.mode = m; st.t = 0; if (m === 'alert') { if (init()) playBuffer(sound, raidBuffer('whine'), { volume: S.whineVolume }); } }

  /** One think. players: the guards' player list (position, noise, moving, running, vis, id). */
  function think(dt, p) {
    st.t += dt;
    st.moving = false;
    switch (st.mode) {
      case 'lie': {
        st.anim = 'lie';
        if (notices(p)) setMode('alert');
        break;
      }
      case 'alert': {
        st.anim = 'idle';
        face(p.position, dt);
        if (notices(p)) st.lost = 0; else st.lost += dt;
        if (st.lost > 3) { setMode('return'); break; }
        if (st.t >= Y.alertFor && st.lost === 0) { setMode('bark'); st.barkIn = 0; st.biteIn = 0.4; st.lost = 0; }
        break;
      }
      case 'bark': {
        if (notices(p) || inReach(p.position, 1.5)) st.lost = 0; else st.lost += dt;
        if (st.lost > Y.loseAfter) { setMode('return'); break; }
        reachPoint(p.position.x, p.position.z, st.targetPos);
        st.moving = runTo(st.targetPos, Y.speed, dt);
        if (!st.moving) face(p.position, dt, 12);
        st.anim = st.moving ? 'run' : 'bark';
        st.barkIn -= dt;
        if (st.barkIn <= 0) { st.barkIn = Y.barkEvery; barkNow(); }
        // Bite: he is on you (within reach of his body) and you are not up out of it.
        st.biteIn -= dt;
        if (flat(dog.position, p.position) < Y.catchRange && p.position.y < 2.6) {
          st.anim = 'bark';
          if (st.biteIn <= 0) { st.biteIn = Y.biteEvery; hooks.onBite?.(Y.biteDamage, dog.position, p); }
        }
        break;
      }
      case 'distracted': {
        reachPoint(sausage.x, sausage.z, st.targetPos);
        st.moving = flat(dog.position, st.targetPos) > Y.sausageReach && runTo(st.targetPos, Y.speed * 0.8, dt);
        st.anim = st.moving ? 'run' : 'sniff';
        if (st.t > Y.sausageDistract) setMode('return');
        break;
      }
      case 'return': {
        st.moving = runTo(lieAt, Y.speed * 0.5, dt);
        st.anim = st.moving ? 'walk' : 'idle';
        if (!st.moving) { setMode('lie'); dog.rotation.y = Math.PI * 0.2; }
        break;
      }
    }
    // Always inside the chain's reach.
    reachPoint(dog.position.x, dog.position.z, st.targetPos);
    dog.position.x = st.targetPos.x; dog.position.z = st.targetPos.z;
  }

  const api = {
    group, dog, kennel, inReach, REACH,
    sight: null,   // the guards' obstacle grid, set by guards.js once it exists (what dulls his hearing)
    get mode() { return st.mode; },
    get level() { return st.level; },
    lieAt,
    reset() {
      st.mode = 'lie'; st.t = 0; st.lost = 0; st.barkIn = 0; st.biteIn = 0; st.acc = 0; st.moving = false; st.anim = 'lie';
      dog.position.copy(lieAt);
      dog.rotation.y = Math.PI * 0.2;
      animateDog(dog, 0, 'lie');
      drawChain();
    },
    /**
     * Every frame the player is here (host / solo). Thinks at three levels: every frame within THINKING.full of the nearest player,
     * ten times a second out to THINKING.off, not at all beyond (he cannot smell or hear you there: smell 12 m, ears 38 m).
     */
    update(dt, players) {
      let p = null, d = Infinity;
      for (const q of players) { const v = flat(q.position, dog.position); if (v < d) { d = v; p = q; } }
      if (!p || d > THINKING.off) { st.level = 2; if (st.anim === 'lie') animateDog(dog, dt, 'lie'); return; }
      const busy = st.mode !== 'lie';
      if (d > THINKING.full && !busy) {
        st.level = 1;
        st.acc += dt;
        if (st.acc < 0.1) { animateDog(dog, dt, st.anim); return; }
        dt = st.acc; st.acc = 0;
      } else { st.level = 0; st.acc = 0; }
      think(dt, p);
      animateDog(dog, dt, st.anim);
      drawChain();
    },
    /** A sausage (G) lands at `spot`: if it is within his chain he goes for it and forgets you for a while. Returns true if he took it. */
    throwSausage(spot) {
      if (!inReach(spot, Y.sausageReach)) return false;
      sausage.copy(spot);
      setMode('distracted');
      return true;
    },
    /** The HUD bars: his ears (a sleeping dog's are duller). He has no sight to speak of at night. */
    watcher() {
      if (st.mode === 'distracted') return null;
      return { x: dog.position.x, z: dog.position.z, gazeDeg: 0, hearThreshold: hearThreshold(Y.hearRunning * (sleeping() ? Y.sleepingFactor : 1)),
        viewDistance: 0, eyeScale: 1, muffle: (x, z) => muffle({ x, y: 1.5, z }), cover: 1 };
    },
    /** Hostile now: barking at you, or biting. */
    get hostile() { return st.mode === 'bark'; },
    snapshot() {
      const r = (v) => Math.round(v * 100) / 100;
      return { m: MODES.indexOf(st.mode), x: r(dog.position.x), z: r(dog.position.z), r: r(dog.rotation.y), a: st.anim };
    },
    applySnapshot(s, dt) {
      const k = 1 - Math.exp(-12 * dt);
      dog.position.x += (s.x - dog.position.x) * k; dog.position.z += (s.z - dog.position.z) * k;
      dog.rotation.y += Math.atan2(Math.sin(s.r - dog.rotation.y), Math.cos(s.r - dog.rotation.y)) * k;
      if (MODES[s.m] !== st.mode) { st.mode = MODES[s.m]; if (st.mode === 'bark') barkNow(); }
      st.anim = s.a;
      animateDog(dog, dt, s.a);
      drawChain();
    },
    stop() { if (sound?.isPlaying) sound.stop(); },
  };
  api.reset();
  return api;
}
