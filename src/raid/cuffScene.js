// The cuffing scene (#242): after a beating, МУСОР walks up, bends over you and snaps the handcuffs
// on your wrists. The view drops to the ground, turns to him, your own hands rise into view and the
// cuffs close with a dry click; then the ZAKUTY screen comes as before (depot.js: onDone).
// Numbers: src/data/cuffing.js. The scene takes over the camera and freezes the player
// (playerControls.setFrozen); the guard is only posed here on the computer that runs the guards.
import * as THREE from 'three';
import { CUFFING as K } from '../data/cuffing.js';
import { GUARD_COLORS as C } from '../data/guards.js';
import { animateGuard } from './guardModel.js';
import { playUI } from '../audio/audio.js';
import { raidBuffer } from './sounds/raidSounds.js';

const ease = (x) => { x = Math.min(1, Math.max(0, x)); return x * x * (3 - 2 * x); };
const span = (t, a, b) => ease((t - a) / (b - a));
const turn = (from, to) => from + Math.atan2(Math.sin(to - from), Math.cos(to - from));   // shortest way round

// camera, scene: the raid place; player: playerControls (setFrozen, pose).
export function createCuffScene({ camera, scene, player }) {
  const euler = new THREE.Euler(0, 0, 0, 'YXZ');
  const v = new THREE.Vector3();

  // Screen overlays: dark edges once you are down, then black. The ZAKUTY text sits above them (z-index 2).
  const layer = (css) => {
    const d = document.createElement('div');
    d.style.cssText = `position:fixed;inset:0;z-index:1;pointer-events:none;display:none;${css}`;
    document.body.appendChild(d);
    return d;
  };
  const vignette = layer('background:radial-gradient(ellipse at center,rgba(10,12,18,0) 30%,rgba(10,12,18,1) 100%)');
  const fade = layer('background:#0a0c12');

  // Your hands, pressed together at the bottom of the view: sleeve + glove (the player body's colours).
  const hands = new THREE.Group();
  const basic = (c) => new THREE.MeshBasicMaterial({ color: c });
  const part = (parent, geo, c, x, y, z) => { const m = new THREE.Mesh(geo, basic(c)); m.position.set(x, y, z); parent.add(m); return m; };
  const cuffRings = new THREE.Group();
  for (const side of [-1, 1]) {
    const arm = new THREE.Group();
    arm.position.set(side * 0.05, 0, 0);
    arm.rotation.set(0.25, -side * 0.12, 0);   // forearms slope up and away, wrists meet in the middle
    part(arm, new THREE.BoxGeometry(0.1, 0.1, 0.34), 0x4a4f3f, 0, 0, 0.17);         // sleeve
    part(arm, new THREE.BoxGeometry(0.09, 0.09, 0.12), 0x2b2d27, 0, 0, -0.04);       // fist
    hands.add(arm);
    const ring = new THREE.Mesh(new THREE.TorusGeometry(0.062, 0.012, 6, 14), basic(C.cuffSteel));
    ring.position.set(side * 0.05, 0.01, 0.1);
    cuffRings.add(ring);
  }
  part(cuffRings, new THREE.BoxGeometry(0.06, 0.012, 0.012), C.cuffSteel, 0, 0.01, 0.1);   // the chain
  hands.add(cuffRings);
  hands.visible = false;
  scene.add(hands);

  let t = 0, running = false, finished = false, cuffer = null, onDone = null, clicked = false;
  let yaw0 = 0, pitch0 = 0, eye0 = 1.7, feetY = 0, startPos = null;
  let handCuffs = null;   // the cuffs in his hand

  function restoreGuard() {
    const p = cuffer?.guard?.userData?.parts;
    if (!p) return;
    p.baton.visible = true;
    if (p.hipCuffs) p.hipCuffs.visible = true;
    if (handCuffs) { handCuffs.parent?.remove(handCuffs); handCuffs = null; }
    p.body.rotation.x = 0;
  }

  function hide() {
    running = false;
    vignette.style.display = 'none';
    fade.style.display = 'none';
    hands.visible = false;
    player.setFrozen(false);
    restoreGuard();
    cuffer = null;
  }

  function start(by, done) {
    t = 0; running = true; finished = false; clicked = false; onDone = done;
    cuffer = by?.guard?.userData?.parts ? by : null;
    camera.rotation.order = 'YXZ';
    euler.setFromQuaternion(camera.quaternion, 'YXZ');
    yaw0 = euler.y; pitch0 = euler.x;
    const pose = player.pose();
    feetY = pose.feetY; eye0 = camera.position.y - feetY;
    startPos = camera.position.clone();
    hands.visible = false;
    cuffRings.visible = false;
    player.setFrozen(true);
    if (cuffer) {
      const g = cuffer.guard, p = g.userData.parts;
      // Too far away to walk up in time: he is moved closer while the view is still falling.
      v.set(g.position.x - startPos.x, 0, g.position.z - startPos.z);
      if (v.length() > K.walk.snapIfFartherThan) { v.setLength(K.walk.snapIfFartherThan); g.position.set(startPos.x + v.x, g.position.y, startPos.z + v.z); }
      // Cuffs leave his hip for his right hand (the baton goes away in the meantime).
      if (p.hipCuffs) p.hipCuffs.visible = false;
      p.baton.visible = false;
      handCuffs = new THREE.Group();
      for (const dx of [-0.04, 0.04]) {
        const r = new THREE.Mesh(new THREE.TorusGeometry(0.035, 0.008, 5, 10), new THREE.MeshBasicMaterial({ color: C.cuffSteel }));
        r.position.set(dx, 0, 0);
        handCuffs.add(r);
      }
      handCuffs.position.set(0, -0.02, 0.05);
      handCuffs.rotation.x = 0.8;
      p.handR.add(handCuffs);
    }
    vignette.style.display = 'block';
    vignette.style.opacity = 0;
  }

  // Pose the guard (host / alone only; a friend's guards are posed by the host's snapshots).
  function poseGuard(dt) {
    if (!cuffer) return;
    const g = cuffer.guard, p = g.userData.parts, u = g.userData;
    v.set(startPos.x - g.position.x, 0, startPos.z - g.position.z);
    const dist = v.length();
    g.rotation.y = Math.atan2(v.x, v.z);
    let walking = false;
    if (t >= K.walk.from && dist > K.walk.stopAt + 0.02) {
      // His own pace, but quick enough to be there on time.
      const speed = Math.max(cuffer.t?.walkSpeed ?? 1.25, (dist - K.walk.stopAt) / Math.max(0.2, K.walk.arriveBy - t));
      const step = Math.min(speed * dt, dist - K.walk.stopAt);
      v.normalize();
      g.position.x += v.x * step; g.position.z += v.z * step;
      walking = true;
    }
    animateGuard(g, dt, walking, 1);
    const k = span(t, K.bend.from, K.bend.to);
    const a = THREE.MathUtils.degToRad(K.bend.torsoDeg) * k;
    // Bend at the hip: tilt the upper body and move it back so the hips stay put.
    const h = u.hipY;
    p.body.rotation.set(a, 0, 0);
    p.body.position.set(0, h - h * Math.cos(a), -h * Math.sin(a));
    p.armR.rotation.x = K.bend.armReach * k + (1 - k) * p.armR.rotation.x;
    p.armL.rotation.x = K.bend.armReach * k + (1 - k) * p.armL.rotation.x;
    p.headPivot.rotation.x = 0.16 - a * 0.7;   // keeps looking at you
  }

  // dt; returns nothing. Call after the guards were updated this frame.
  function update(dt, { poseGuards = true } = {}) {
    if (!running) return;
    dt = Math.min(dt, 0.05);
    t += dt;
    if (poseGuards) poseGuard(dt);

    // --- the camera ---
    const down = span(t, 0, K.fall.end);
    camera.position.y = feetY + THREE.MathUtils.lerp(eye0, K.fall.eyeHeight, down);
    camera.position.x = startPos.x; camera.position.z = startPos.z;
    let yaw = yaw0, pitch = pitch0;
    const turnK = span(t, K.look.from, K.look.to);
    if (cuffer && turnK > 0) {
      cuffer.guard.userData.parts.headPivot.getWorldPosition(v);
      v.sub(camera.position);
      const ty = Math.atan2(-v.x, -v.z), tp = Math.atan2(v.y, Math.hypot(v.x, v.z));
      yaw = yaw0 + (turn(yaw0, ty) - yaw0) * turnK;
      pitch = pitch0 + (tp - pitch0) * turnK;
    }
    euler.set(pitch, yaw, THREE.MathUtils.degToRad(K.fall.rollDeg) * down, 'YXZ');
    camera.quaternion.setFromEuler(euler);

    // --- the screen ---
    vignette.style.opacity = String(down * K.vignette);
    const fadeK = span(t, K.fade.from, K.total);
    fade.style.display = fadeK > 0 ? 'block' : 'none';
    fade.style.opacity = String(fadeK);

    // --- your hands and the cuffs ---
    if (t >= K.hands.from) {
      const up = span(t, K.hands.from, K.hands.to);
      hands.visible = true;
      hands.position.copy(camera.position);
      hands.quaternion.copy(camera.quaternion);
      // Camera-local offsets: rise from below the view into the bottom centre.
      v.set(0, THREE.MathUtils.lerp(-0.55, -0.24, up), -0.42).applyQuaternion(camera.quaternion);
      hands.position.add(v);
      if (t >= K.hands.snapAt) {
        if (!clicked) { clicked = true; playUI(raidBuffer('cuffClick'), { volume: K.clickVolume, scene }); }
        cuffRings.visible = true;
        cuffRings.scale.setScalar(1 + Math.max(0, 0.25 - (t - K.hands.snapAt) * 2));   // a quick tighten
      }
    }

    if (t >= K.total) {
      // The last frame holds (fade, hands, bent guard) under the ZAKUTY text until reset().
      t = K.total;
      if (!finished) { finished = true; onDone?.(); onDone = null; }
    }
  }

  return {
    get active() { return running && !finished; },
    start, update,
    // Back to normal (leaving the depot): overlays gone, the guard's things back.
    reset: hide,
  };
}
