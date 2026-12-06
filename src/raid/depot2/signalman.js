// The signalman (dyżurny ruchu) in the signal box (#314, 3b). He sits upstairs at the desk and never walks. He looks out of
// his windows only, with a man's eyes (the guards' maths, detection.js: sharp in the middle, shapes at the sides, nothing
// behind), so only the directions of the three glazed walls are checked and the brick below the sill hides what stands
// right under the box. At night an unlit person is seen only up close; in a torch beam or a lamp's pool from far away.
// If he is SURE he saw someone on or near the tracks he picks up the phone ("Halo, wartownia?...") and the nearest free
// guard comes to check the spot where you were seen: he is called to look, not sent after you.
//   look (gazing out of a window, or writing in the log: sees nothing) -> phone (4.5 s) -> look
import * as THREE from 'three';
import { createGuard, animateGuard, setSeated, setTorch } from '../guardModel.js';
import { createSpeechBubble } from '../guardBubble.js';
import { mat } from './kit.js';
import { sightMargin, eyeSensitivity, fillFactor, coverOfHits, moveLevelOf } from '../detection.js';
import { blocksSight } from '../navObstacles.js';
import { EYE } from '../../data/stealth.js';
import { SIGNALMAN as G, THINKING } from '../../data/depot2Guards.js';

const flat = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
const rand = ([a, b]) => a + Math.random() * (b - a);
const norm180 = (d) => ((d + 180) % 360 + 360) % 360 - 180;
const _eye = { x: 0, y: 0, z: 0 };
const _ray = new THREE.Ray(), _hit = new THREE.Vector3(), _o = new THREE.Vector3(), _d = new THREE.Vector3();

/**
 * sightBoxes: the guards' obstacle grid (what he cannot see through outside); blockers: the 3D crate grid.
 * guards: () => the GuardPost list (he phones the nearest free one).
 */
export function createSignalman({ scene, sightBoxes = null, blockers = null, guards = () => [] }) {
  const seat = G.seat;
  const model = createGuard('musor');            // an old man in a cap: no torch, sitting with a glass of tea
  setTorch(model, false);
  model.userData.parts.light.visible = false;    // not a light source at all (one light less in the scene)
  setSeated(model, 'drink');
  model.position.set(seat.x, seat.y, seat.z);
  scene.add(model);

  // A speech bubble above the roof (the roof is solid: a bubble inside the box could never be seen), the lit window and his lamp.
  const bubbleAt = new THREE.Group();
  bubbleAt.position.set(seat.x, seat.y + 0.7, seat.z);
  scene.add(bubbleAt);
  const bubble = createSpeechBubble(bubbleAt);
  const glow = new THREE.Group();
  scene.add(glow);
  const paneMat = new THREE.MeshBasicMaterial({ color: G.glow.color });
  for (const x of [-88.5, -86.5, -85.5]) {                                  // three panes of the north wall glow warm from outside (pane 2, at x -87.5, is the open one)
    const m = new THREE.Mesh(new THREE.BoxGeometry(0.9, 1.4, 0.02), paneMat);
    m.position.set(x, 4.65, -8.06);
    glow.add(m);
  }
  const chair = new THREE.Mesh(new THREE.BoxGeometry(0.42, 0.46, 0.42), mat(0x4a3f2e));   // his chair (the room's own stool is by the desk)
  chair.position.set(seat.x, seat.y + 0.23, seat.z);
  glow.add(chair);
  const lamp = new THREE.PointLight(G.glow.light, G.glow.intensity, G.glow.range, 1.6);
  lamp.position.set(seat.x + 1.0, seat.y + 1.7, seat.z - 0.6);
  glow.add(lamp);

  const eye = new THREE.Vector3(seat.x, seat.y + G.eyeUp, seat.z);
  const st = {
    state: 'look', t: 0, hold: 3, yaw: 0, want: 0, writing: false,
    awareness: 0, sinceSure: Infinity, seeing: false, seeMargin: 0, cover: 1, windowOk: false,
    seenAt: new THREE.Vector3(), phoneCd: 0, acc: 0, level: 0, sip: 0, sipIn: 5, called: null,
  };

  const pickLook = () => {
    const total = G.looks.reduce((s, l) => s + l.weight, 0);
    let r = Math.random() * total, pick = G.looks[0];
    for (const l of G.looks) { r -= l.weight; if (r <= 0) { pick = l; break; } }
    st.writing = pick.yaw === null;
    if (!st.writing) st.want = THREE.MathUtils.degToRad(pick.yaw);
    st.hold = rand(pick.hold);
    st.t = 0;
  };

  // The line from his eye to `pt` must go through a window: which wall it crosses, where, and how high.
  function throughWindow(pt) {
    for (const w of G.windows) {
      const a = w.axis === 'z' ? eye.z : eye.x, b = w.axis === 'z' ? pt.z : pt.x;
      if ((w.at - a) * (w.at - b) >= 0 || b === a) continue;               // the plane is not between us
      const t = (w.at - a) / (b - a);
      const along = w.axis === 'z' ? eye.x + (pt.x - eye.x) * t : eye.z + (pt.z - eye.z) * t;
      const y = eye.y + (pt.y - eye.y) * t;
      if (along >= w.from && along <= w.to && y >= G.sill && y <= G.head) return true;
    }
    return false;
  }
  // Clear air outside: the guards' obstacle grid (the box he sits in is ignored: it holds his eye), then the 3D crates.
  function clearLine(pt) {
    _eye.x = eye.x; _eye.y = eye.y; _eye.z = eye.z;
    if (sightBoxes && blocksSight(_eye, pt, sightBoxes)) return false;
    if (!blockers) return true;
    _o.copy(eye);
    _d.set(pt.x - eye.x, pt.y - eye.y, pt.z - eye.z);
    const dist = _d.length();
    _ray.set(_o, _d.normalize());
    for (const box of blockers.query ? blockers.query(_eye, pt) : blockers) {
      if (box.containsPoint(_o)) continue;
      if (_ray.intersectBox(box, _hit) && _hit.distanceTo(_o) < dist - 0.3) return false;
    }
    return true;
  }

  const opts = { viewDistance: G.viewDistance, eyeScale: G.coneAngle / EYE.refCone, moveLevel: 0 };
  // Is this player seen, this very moment? Cheap questions first: asleep? close enough? in his view? through a window? then the rays.
  function sees(p) {
    st.seeMargin = 0; st.windowOk = false;
    if (st.writing || st.state === 'phone') return false;
    const dx = p.position.x - eye.x, dz = p.position.z - eye.z, dist = Math.hypot(dx, dz);
    if (dist > G.viewDistance) return false;
    const off = norm180(THREE.MathUtils.radToDeg(Math.atan2(dx, dz) - st.yaw));
    opts.moveLevel = moveLevelOf(p.moving, p.running);
    if (eyeSensitivity(off, opts.eyeScale, opts.moveLevel) <= 0) return false;
    const points = p.points ?? [p.position];
    const hits = points.map((pt) => throughWindow(pt) && clearLine(pt));
    st.windowOk = hits.some(Boolean);
    if (!st.windowOk) return false;
    st.cover = coverOfHits(hits);
    st.seeMargin = sightMargin((p.vis ?? 1) * 100, dist, off, opts, st.cover, p.hidden ?? 0);
    return st.seeMargin >= 1;
  }

  // Who he rings: the nearest guard who is free (not after you, not on the alarm ring, not paid off). He tells him where.
  function phone(at) {
    const list = guards().slice().sort((a, b) => flat(a.guard.position, eye) - flat(b.guard.position, eye));
    st.called = null;
    for (const g of list) if (g.reportTheft(at, 'phoneCheck')) { st.called = g; break; }
    st.state = 'phone'; st.t = 0;
    st.phoneCd = G.phoneCooldown;
    bubble.say(G.line);
  }

  const api = {
    model, glow,
    get state() { return st.state; },
    get awareness() { return st.awareness; },
    get level() { return st.level; },
    get called() { return st.called; },
    get seeing() { return st.seeing; },
    get seeMargin() { return st.seeMargin; },   // for tests: how far past the threshold you are (>= 1 is seen)
    reset() {
      st.state = 'look'; st.awareness = 0; st.sinceSure = Infinity; st.seeing = false; st.phoneCd = 0; st.called = null; st.acc = 0;
      st.yaw = 0; st.want = 0; st.sip = 0; pickLook();
      model.rotation.y = st.yaw;
      model.userData.sip = 0;
      bubble.hide();
    },
    /**
     * Every frame the player is here (host / solo). Thinks every frame within THINKING.full of the nearest player, ten times a
     * second out to THINKING.off, and not at all beyond: he sees G.viewDistance (26 m) at most, so nothing to check out there.
     */
    update(dt, players) {
      st.phoneCd -= dt;
      st.t += dt;
      // His chair: turns towards where he wants to look; a sip of tea now and then.
      const dy = Math.atan2(Math.sin(st.want - st.yaw), Math.cos(st.want - st.yaw));
      st.yaw += Math.min(Math.abs(dy), G.turnSpeed * dt) * Math.sign(dy);
      model.rotation.y = st.yaw;
      st.sipIn -= dt;
      if (st.sipIn <= 0) { st.sip = st.sip > 0 ? 0 : 1; st.sipIn = st.sip ? 1.2 : rand([6, 14]); }
      model.userData.sip += (st.sip - model.userData.sip) * Math.min(1, 5 * dt);
      animateGuard(model, dt, false, 1);
      if (st.state === 'phone') {
        if (st.t > G.phoneFor) { st.state = 'look'; pickLook(); }
        return;
      }
      if (st.t > st.hold) pickLook();
      let p = null, d = Infinity;
      for (const q of players) { const v = flat(q.position, eye); if (v < d) { d = v; p = q; } }
      if (!p || d > THINKING.off || d > G.viewDistance + 5) { st.level = 2; st.seeing = false; st.awareness = Math.max(0, st.awareness - dt * G.forget); st.windowOk = false; return; }
      let step = dt;
      if (d > THINKING.full) {
        st.level = 1; st.acc += dt;
        if (st.acc < G.thinkSaving) return;
        step = st.acc; st.acc = 0;
      } else { st.level = 0; st.acc = 0; }
      st.seeing = sees(p);
      if (st.seeing) st.awareness = Math.min(1, st.awareness + (step / G.sureFor) * fillFactor(st.seeMargin));
      else st.awareness = Math.max(0, st.awareness - step * G.forget);
      if (st.seeing && st.awareness >= G.sureAt) {
        st.sinceSure = 0;
        st.seenAt.set(p.position.x, 0, p.position.z);
        if (st.phoneCd <= 0) phone(st.seenAt);
      } else st.sinceSure += step;
    },
    /** For the HUD bars: his eyes, only while he is looking out and you stand where a window gives him a line. */
    watcher() {
      const looking = !st.writing && st.state === 'look' && st.windowOk;
      return { x: eye.x, z: eye.z, gazeDeg: THREE.MathUtils.radToDeg(st.yaw), hearThreshold: Infinity, viewDistance: looking ? G.viewDistance : 0,
        eyeScale: opts.eyeScale, muffle: () => 1, cover: st.cover };
    },
    tick(dt, camera) { bubble.update(dt, camera); },
    snapshot() { return { y: Math.round(st.yaw * 100) / 100, p: st.state === 'phone' ? 1 : 0, w: st.writing ? 1 : 0, s: Math.round(model.userData.sip * 10) / 10 }; },
    applySnapshot(s, dt) {
      const k = 1 - Math.exp(-10 * dt);
      st.yaw += Math.atan2(Math.sin(s.y - st.yaw), Math.cos(s.y - st.yaw)) * k;
      model.rotation.y = st.yaw;
      model.userData.sip = s.s;
      if (s.p && st.state !== 'phone') { st.state = 'phone'; bubble.say(G.line); } else if (!s.p) st.state = 'look';
      animateGuard(model, dt, false, 1);
    },
    stop() { bubble.hide(); },
  };
  api.reset();
  return api;
}
