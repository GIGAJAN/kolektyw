// Playing with friends: what you see of them. Each friend in the same place
// as you is a simple figure (boxes, like the guards) in a jacket of their
// colour, with their name above the head. 10 times a second we tell the
// others where we are. Runs its own small loop, so the rest of the game
// doesn't need to know about it.
import * as THREE from 'three';
import { NET, PLAYER_COLOURS } from '../data/net.js';
import { isOnline, send, friendList, placeSeed, onFriendTook } from './net.js';
import { currentNoise, currentVisibility, isCrouching } from '../raid/stealth.js';

// camera: the player's eyes. player: walking controls. views: views.js (active place). places: every place by id.
export function startNetAvatars({ camera, player, views, places }) {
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

  function frame(now) {
    requestAnimationFrame(frame);
    const dt = Math.min(0.1, (now - prev) / 1000);
    prev = now;
    if (!isOnline()) {
      for (const f of figures.values()) f.group.visible = false;
      return;
    }

    // Friends in the same place (and the same generated building) are shown.
    const here = places[views.active]?.scene;
    const seen = new Set();
    for (const fr of friendList()) {
      seen.add(fr.id);
      let fig = figures.get(fr.id);
      if (!fig) { fig = createFigure(fr); figures.set(fr.id, fig); fig.group.position.set(fr.x, 0, fr.z); }
      if (fig.tagName !== `${fr.name}|${fr.slot}`) updateTag(fig, fr);
      const fresh = performance.now() - fr.seen < NET.forgetAfter * 1000;
      const show = fresh && here && fr.place === views.active && fr.seed === placeSeed(views.active);
      fig.group.visible = !!show;
      if (!show) continue;
      if (fig.group.parent !== here) { here.add(fig.group); fig.group.position.set(fr.x, 0, fr.z); }
      // Glide towards the last known spot, so 10 updates a second still look smooth.
      const k = 1 - Math.exp(-NET.smoothing * dt);
      fig.group.position.x += (fr.x - fig.group.position.x) * k;
      fig.group.position.z += (fr.z - fig.group.position.z) * k;
      let turn = fr.yaw - fig.group.rotation.y;
      turn = Math.atan2(Math.sin(turn), Math.cos(turn));
      fig.group.rotation.y += turn * k;
      // Legs swing while they walk.
      fig.walk = fr.moving ? fig.walk + dt * 9 : fig.walk * 0.85;
      const swing = fr.moving ? Math.sin(fig.walk) * 0.5 : 0;
      fig.legs[0].rotation.x = swing;
      fig.legs[1].rotation.x = -swing;
      // Crouching friends sink down (the name tag stays readable above them).
      const sy = fr.crouch ? 0.62 : 1;
      fig.body.scale.y += (sy - fig.body.scale.y) * k;
    }
    for (const [id, fig] of figures) {
      if (seen.has(id)) continue;
      fig.group.removeFromParent();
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
    send({ t: 's', place: views.active, seed: placeSeed(views.active), x: camera.position.x, z: camera.position.z, yaw: euler.y, moving, running,
      crouch: isCrouching(), noise: Math.round(currentNoise() * 100) / 100, vis: Math.round(currentVisibility() * 100) / 100 });
  }, 1000 / NET.sendPerSecond);
}

// A plain figure: dark trousers, a jacket in the player's colour, a cap, a
// flashlight in the right hand. About 1.8 m tall; it faces -z like the camera.
function createFigure(fr) {
  const root = new THREE.Group();
  const group = new THREE.Group(); // the body: squashed down when they crouch
  root.add(group);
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
  box(group, 0.48, 0.62, 0.28, jacket, 0, 1.22, 0);
  box(group, 0.13, 0.58, 0.15, jacket, -0.32, 1.2, 0);
  const arm = box(group, 0.13, 0.58, 0.15, jacket, 0.32, 1.22, -0.12);
  arm.rotation.x = -0.5; // holding the flashlight forward
  box(group, 0.07, 0.07, 0.2, mat(0x2b2d27), 0.32, 1.02, -0.38);
  box(group, 0.06, 0.06, 0.01, new THREE.MeshBasicMaterial({ color: 0xffe3a8 }), 0.32, 1.02, -0.485); // its lit glass
  box(group, 0.24, 0.26, 0.24, skin, 0, 1.68, 0);
  box(group, 0.27, 0.08, 0.3, mat(0x2b2d27), 0, 1.83, -0.02); // cap
  // Name tag: always faces you, never hidden by fog.
  const canvas = document.createElement('canvas');
  canvas.width = 256; canvas.height = 48;
  const tex = new THREE.CanvasTexture(canvas);
  const tag = new THREE.Sprite(new THREE.SpriteMaterial({ map: tex, transparent: true, depthWrite: false, fog: false }));
  tag.scale.set(1.2, 0.225, 1);
  tag.position.y = 2.15;
  root.add(tag);
  return { group: root, body: group, legs, canvas, tex, tag, walk: 0, tagName: '' };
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
