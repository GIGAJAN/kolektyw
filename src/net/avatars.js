// Playing with friends: what you see of them. Each friend in the same place
// as you is a simple figure (boxes, like the guards) in a jacket of their
// colour, with their name above the head. 10 times a second we tell the
// others where we are. Runs its own small loop, so the rest of the game
// doesn't need to know about it.
import * as THREE from 'three';
import { NET, PLAYER_COLOURS, BOOST } from '../data/net.js';
import { PLAYER } from '../data/player.js';
import { isOnline, send, friendList, placeSeed, onFriendTook } from './net.js';
import { currentNoise, currentVisibility, isCrouching } from '../raid/stealth.js';

// Each friend's body is also a solid box in `colliders` (the list the walking controls check): a crouching
// friend is a step you can jump onto, and from their back you reach ledges you can't reach alone.
// camera: the player's eyes. player: walking controls. views: views.js (active place). places: every place by id.
// colliders: main.js's list of everything solid here (views.js refills it when you change place).
export function startNetAvatars({ camera, player, views, places, colliders = [] }) {
  const figures = new Map(); // friend id -> { group, legs, tagName }
  const euler = new THREE.Euler(0, 0, 0, 'YXZ');
  const last = new THREE.Vector3();
  let prev = performance.now();

  // Tell the others which piece you picked up (pickup.js fires 'raid:took').
  window.addEventListener('raid:took', (e) => {
    const netId = e.detail?.netId;
    if (!isOnline() || !(netId >= 0)) return;
    send({ t: 'took', place: views.active, seed: placeSeed(views.active), netId });
  });
  // ...and take away what they picked up, if it's in the same building as yours.
  onFriendTook(({ place, seed, netId }) => {
    if (place !== views.active || seed !== placeSeed(place)) return;
    window.dispatchEvent(new CustomEvent('net:took', { detail: { place, netId } }));
  });

  const dropBox = (fig) => {
    const i = colliders.indexOf(fig.box);
    if (i >= 0) colliders.splice(i, 1);
  };

  // A friend's box, over their smoothed figure. Never traps you: if you're inside it (they walked
  // into you, or you into them) and your feet are too low to be climbing onto it, it's empty for this frame.
  function updateBox(fig, fr, k) {
    const topWant = fr.prone ? BOOST.proneTop : fr.crouch ? BOOST.crouchTop : BOOST.standTop;
    fig.top += (topWant - fig.top) * k; // rises a bit per frame when they stand up, so you're lifted along
    const { x, y, z } = fig.group.position;
    const h = BOOST.half;
    fig.box.min.set(x - h, y, z - h);
    fig.box.max.set(x + h, y + fig.top, z + h);
    const me = camera.position, r = PLAYER.radius;
    const feet = player?.pose?.().feetY ?? 0;
    const inside = me.x + r > fig.box.min.x && me.x - r < fig.box.max.x && me.z + r > fig.box.min.z && me.z - r < fig.box.max.z;
    // (mantle, not stepHeight: a jump onto their back moves you into the box while your feet are still low)
    if (inside && feet < fig.box.max.y - PLAYER.mantle) fig.box.makeEmpty();
    if (!colliders.includes(fig.box)) colliders.push(fig.box);
  }

  function frame(now) {
    requestAnimationFrame(frame);
    const dt = Math.min(0.1, (now - prev) / 1000);
    prev = now;
    if (!isOnline()) {
      for (const f of figures.values()) { f.group.visible = false; dropBox(f); }
      return;
    }

    // Friends in the same place (and the same generated building) are shown.
    const here = places[views.active]?.scene;
    const seen = new Set();
    for (const fr of friendList()) {
      seen.add(fr.id);
      let fig = figures.get(fr.id);
      if (!fig) { fig = createFigure(fr); figures.set(fr.id, fig); fig.group.position.set(fr.x, fr.y, fr.z); }
      if (fig.tagName !== `${fr.name}|${fr.slot}`) updateTag(fig, fr);
      const fresh = performance.now() - fr.seen < NET.forgetAfter * 1000;
      const show = fresh && here && fr.place === views.active && fr.seed === placeSeed(views.active);
      fig.group.visible = !!show && !fr.hide; // hidden in a locker or wagon: not there at all
      if (!show || fr.hide) { dropBox(fig); continue; }
      if (fig.group.parent !== here) { here.add(fig.group); fig.group.position.set(fr.x, fr.y, fr.z); }
      // Glide towards the last known spot, so 10 updates a second still look smooth.
      const k = 1 - Math.exp(-NET.smoothing * dt);
      fig.group.position.x += (fr.x - fig.group.position.x) * k;
      fig.group.position.z += (fr.z - fig.group.position.z) * k;
      fig.group.position.y += (fr.y - fig.group.position.y) * k;
      let turn = fr.yaw - fig.group.rotation.y;
      turn = Math.atan2(Math.sin(turn), Math.cos(turn));
      fig.group.rotation.y += turn * k;
      // Legs swing while they walk (slowly lying down, not at all on a ladder).
      fig.walk = fr.moving ? fig.walk + dt * (fr.prone ? 4 : 9) : fig.walk * 0.85;
      const swing = fr.moving && !fr.climb ? Math.sin(fig.walk) * (fr.prone ? 0.2 : 0.5) : 0;
      fig.legs[0].rotation.x = swing;
      fig.legs[1].rotation.x = -swing;
      // Poses ease in: lying flat along their facing, climbing (arms up, a slow bob), leaning from the hip.
      const ease = (a, to) => a + (to - a) * k;
      fig.prone = ease(fig.prone, fr.prone ? 1 : 0);
      fig.climb = ease(fig.climb, fr.climb ? 1 : 0);
      fig.lean = ease(fig.lean, fr.lean);
      fig.body.rotation.x = -Math.PI / 2 * fig.prone;
      const bob = fr.climb && fr.moving ? Math.sin(fig.walk * 0.5) * 0.03 : 0;
      fig.body.position.y = 0.15 * fig.prone + bob;
      fig.armR.rotation.x = 0.5 + (2.8 - 0.5) * fig.climb;
      fig.armL.rotation.x = 2.8 * fig.climb;
      const tilt = -fig.lean * 0.6;
      fig.upper.rotation.z = tilt;
      fig.upper.position.set(0.9 * Math.sin(tilt), 0.9 * (1 - Math.cos(tilt)), 0);
      fig.tag.position.y += ((fr.prone ? 0.8 : 2.15) - fig.tag.position.y) * k;
      // Crouching friends sink down (the name tag stays readable above them).
      const sy = fr.crouch && !fr.prone ? 0.62 : 1;
      fig.body.scale.y += (sy - fig.body.scale.y) * k;
      updateBox(fig, fr, k);
    }
    for (const [id, fig] of figures) {
      if (seen.has(id)) continue;
      fig.group.removeFromParent();
      dropBox(fig);
      figures.delete(id);
    }
  }
  requestAnimationFrame(frame);

  // Where am I? Sent on a timer, not with the picture: a browser stops drawing a tab
  // that's in the background, but friends should still see you standing there.
  setInterval(() => {
    if (!isOnline()) return;
    euler.setFromQuaternion(camera.quaternion);
    const moving = last.distanceToSquared(camera.position) > 1e-4;
    last.copy(camera.position);
    const running = moving && !!player?.isRunning(); // running is loud: the host's guards hear it
    // Also how loud, how lit and whether you crouch: the host's guards judge friends the same way as the host.
    const pose = player?.pose?.() ?? {};
    // x, z are where the body is: the head leans out sideways (Q / E), the feet don't.
    send({ t: 's', place: views.active, seed: placeSeed(views.active), x: camera.position.x - (pose.leanX ?? 0), z: camera.position.z - (pose.leanZ ?? 0), yaw: euler.y, moving, running,
      y: Math.round((pose.feetY ?? 0) * 100) / 100, prone: !!pose.prone, lean: Math.round((pose.lean ?? 0) * 100) / 100, climb: !!pose.climbing, hide: !!pose.hiding,
      crouch: isCrouching(), noise: Math.round(currentNoise() * 100) / 100, vis: Math.round(currentVisibility() * 100) / 100 });
  }, 1000 / NET.sendPerSecond);
}

// A plain figure: dark trousers, a jacket in the player's colour, a cap, a
// flashlight in the right hand. About 1.8 m tall; it faces -z like the camera.
function createFigure(fr) {
  const root = new THREE.Group();
  const group = new THREE.Group(); // the body: squashed down when they crouch, laid flat when prone
  root.add(group);
  const upper = new THREE.Group(); // torso, arms, head: leans sideways from the hip (the legs stay put)
  group.add(upper);
  const colours = PLAYER_COLOURS[fr.slot] ?? PLAYER_COLOURS[0];
  const mat = (c) => new THREE.MeshStandardMaterial({ color: c, roughness: 0.9 });
  const box = (parent, w, h, d, m, x, y, z) => {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), m);
    mesh.position.set(x, y, z);
    parent.add(mesh);
    return mesh;
  };
  const trousers = mat(0x2b2d27), jacket = mat(colours.jacket), skin = mat(0x8d7059);
  const legs = [-0.11, 0.11].map((x) => {
    const pivot = new THREE.Group(); // swings from the hip
    pivot.position.set(x, 0.9, 0);
    box(pivot, 0.15, 0.88, 0.17, trousers, 0, -0.45, 0);
    box(pivot, 0.16, 0.08, 0.26, mat(0x14160f), 0, -0.86, -0.04); // boot
    group.add(pivot);
    return pivot;
  });
  box(upper, 0.48, 0.62, 0.28, jacket, 0, 1.22, 0);
  // Arms hang from the shoulder, so they can swing up on a ladder.
  const armAt = (x) => {
    const pivot = new THREE.Group();
    pivot.position.set(x, 1.5, 0);
    box(pivot, 0.13, 0.58, 0.15, jacket, 0, -0.29, 0);
    upper.add(pivot);
    return pivot;
  };
  const armL = armAt(-0.32);
  const armR = armAt(0.32);
  armR.rotation.x = 0.5; // holding the flashlight forward
  box(upper, 0.07, 0.07, 0.2, mat(0x2b2d27), 0.32, 1.02, -0.38);
  box(upper, 0.06, 0.06, 0.01, new THREE.MeshBasicMaterial({ color: 0xffe3a8 }), 0.32, 1.02, -0.485); // its lit glass
  box(upper, 0.24, 0.26, 0.24, skin, 0, 1.68, 0);
  box(upper, 0.27, 0.08, 0.3, mat(0x2b2d27), 0, 1.83, -0.02); // cap
  // Name tag: always faces you, never hidden by fog.
  const canvas = document.createElement('canvas');
  canvas.width = 256; canvas.height = 48;
  const tex = new THREE.CanvasTexture(canvas);
  const tag = new THREE.Sprite(new THREE.SpriteMaterial({ map: tex, transparent: true, depthWrite: false, fog: false }));
  tag.scale.set(1.2, 0.225, 1);
  tag.position.y = 2.15;
  root.add(tag);
  return { group: root, body: group, upper, armL, armR, legs, canvas, tex, tag, walk: 0, tagName: '', prone: 0, climb: 0, lean: 0, top: BOOST.standTop, box: new THREE.Box3() };
}

function updateTag(fig, fr) {
  const g = fig.canvas.getContext('2d');
  g.clearRect(0, 0, 256, 48);
  g.font = 'bold 26px monospace';
  g.textAlign = 'center';
  g.lineWidth = 6;
  g.strokeStyle = 'rgba(0,0,0,.8)';
  g.strokeText(fr.name, 128, 34);
  g.fillStyle = (PLAYER_COLOURS[fr.slot] ?? PLAYER_COLOURS[0]).name;
  g.fillText(fr.name, 128, 34);
  fig.tex.needsUpdate = true;
  fig.tagName = `${fr.name}|${fr.slot}`;
}
