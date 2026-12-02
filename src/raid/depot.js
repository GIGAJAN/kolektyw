// The railway depot raid scene, wired into the game as an OPTIONAL scene.
//
// It only starts when the address ends with ?scene=depot. Without that switch this
// module does nothing at all and the test room behaves exactly as it did before, which
// is the point: the skeleton (#42) stays in charge and nothing here can get in its way.
//
// It also builds its own HUD from JavaScript, so index.html never has to be touched.

import * as THREE from 'three';
import { GuardPost } from './guardAI.js';

const HUD = `
<div id="raidHud" style="position:fixed;top:14px;left:16px;pointer-events:none;
     font:13px/1.4 monospace;color:#c9c2b0;text-shadow:0 0 6px #000">
  <div>PIENIĄDZE: <b id="raidMoney" style="color:#ffe3a8">120</b></div>
  <div style="margin-top:8px">HAŁAS</div>
  <div style="width:180px;height:8px;background:#2b2e27;margin-top:6px">
    <div id="raidNoise" style="height:100%;width:0%;background:#c0603f;transition:width .2s"></div>
  </div>
</div>
<div id="raidState" style="position:fixed;top:14px;right:16px;text-align:right;color:#9a8a4e;
     font:13px/1.4 monospace;text-shadow:0 0 6px #000;pointer-events:none"></div>
<div id="raidSubs" style="position:fixed;bottom:92px;left:50%;transform:translateX(-50%);
     width:min(760px,90vw);text-align:center;pointer-events:none;font:13px/1.4 monospace">
  <div id="raidWho" style="font-size:11px;color:#9a8a4e;letter-spacing:2px;margin-bottom:4px"></div>
  <div id="raidRu" style="font-size:20px;color:#ffe3a8;text-shadow:0 0 8px #000"></div>
  <div id="raidPl" style="font-size:13px;color:#8e8a7c;margin-top:4px"></div>
</div>
<div id="raidPrompt" style="position:fixed;bottom:46px;left:50%;transform:translateX(-50%);
     background:#1a1c18;border:1px solid #9a8a4e;padding:10px 18px;color:#ffe3a8;
     font:13px/1.4 monospace;display:none"></div>
<div id="raidCaught" style="position:fixed;inset:0;background:rgba(60,18,12,.55);display:none;
     align-items:center;justify-content:center;font:34px/1 monospace;letter-spacing:6px;color:#ffd9c0">ZŁAPANY</div>
`;

const STATE_PL = {
  patrol: 'patroluje', drink: 'pije', suspicious: 'coś usłyszał', approach: 'idzie do ciebie',
  shakedown: 'targuje się', release: 'spuszcza psa', chase: 'goni', giveup: 'odpuszcza',
  bribed: 'przekupiony',
};

/**
 * Starts the depot raid, but only when asked for.
 * @param {boolean} [force] start it without the ?scene=depot switch (scene menus, tests)
 * @returns {{update: Function, stop: Function}|null} null when it was not asked for —
 *          the caller then carries on exactly as before.
 */
export function maybeStartDepot({ scene, camera, renderer, controls, room, force = false }) {
  if (!force && new URLSearchParams(location.search).get('scene') !== 'depot') return null;

  // Remember what we are about to change, so stop() can put it all back.
  const previous = { background: scene.background, fog: scene.fog, controls: controls && controls.enabled };
  let live = true;

  // Step aside for the raid: the test room and its orbit camera are not part of it.
  if (room) scene.remove(room);
  if (controls) controls.enabled = false;

  const fogColor = 0x14160f;
  scene.background = new THREE.Color(fogColor);
  scene.fog = new THREE.Fog(fogColor, 6, 46);

  const flat = (c) => new THREE.MeshLambertMaterial({ color: c, flatShading: true });
  const world = new THREE.Group();
  scene.add(world);

  world.add(new THREE.AmbientLight(0x6b7a6b, 0.5));
  const moon = new THREE.DirectionalLight(0x9fb0c0, 0.35);
  moon.position.set(-8, 14, 6);
  world.add(moon);

  const ground = new THREE.Mesh(new THREE.PlaneGeometry(90, 90), flat(0x2b2b26));
  ground.rotation.x = -Math.PI / 2;
  world.add(ground);

  // Rails and sleepers, so it reads as a depot and not an empty field.
  for (const x of [-1.2, 1.2]) {
    const rail = new THREE.Mesh(new THREE.BoxGeometry(0.12, 0.12, 80), flat(0x4a4338));
    rail.position.set(x, 0.12, 0);
    world.add(rail);
  }
  for (let z = -38; z < 38; z += 2.2) {
    const sleeper = new THREE.Mesh(new THREE.BoxGeometry(3.2, 0.1, 0.42), flat(0x332c24));
    sleeper.position.set(0, 0.05, z);
    world.add(sleeper);
  }

  // Crates to hide behind — they stop his eyes, but never the dog's nose.
  const crateMat = flat(0x4a3f2e);
  for (const [x, z, s] of [[-7, -6, 1.3], [6, 4, 1.1], [-9, 10, 1.6], [8, -13, 1.2], [-5, 20, 1.4], [10, 16, 1.0]]) {
    const crate = new THREE.Mesh(new THREE.BoxGeometry(s, s, s), crateMat);
    crate.position.set(x, s / 2, z);
    crate.rotation.y = Math.random();
    world.add(crate);
  }

  // The car: the extraction point you came in on.
  // Object3D.position is read-only in three.js, so it is always set with position.set().
  const car = new THREE.Group();
  const carBody = new THREE.Mesh(new THREE.BoxGeometry(1.7, 0.6, 3.9), flat(0x3b4038));
  carBody.position.set(0, 0.62, 0);
  car.add(carBody);
  const carCabin = new THREE.Mesh(new THREE.BoxGeometry(1.5, 0.52, 1.9), flat(0x2f332c));
  carCabin.position.set(0, 1.14, -0.15);
  car.add(carCabin);
  for (const [wx, wz] of [[-0.82, 1.3], [0.82, 1.3], [-0.82, -1.3], [0.82, -1.3]]) {
    const wheel = new THREE.Mesh(new THREE.CylinderGeometry(0.33, 0.33, 0.2, 10), flat(0x171514));
    wheel.rotation.z = Math.PI / 2;
    wheel.position.set(wx, 0.33, wz);
    car.add(wheel);
  }
  car.position.set(3.4, 0, 25);
  car.rotation.y = 0.3;
  world.add(car);

  // ---- HUD, built here so index.html stays untouched ----
  const hud = document.createElement('div');
  hud.innerHTML = HUD;
  document.body.appendChild(hud);
  const el = (id) => document.getElementById(id);
  const ui = {
    money: el('raidMoney'), noise: el('raidNoise'), who: el('raidWho'),
    ru: el('raidRu'), pl: el('raidPl'), prompt: el('raidPrompt'),
    caught: el('raidCaught'), state: el('raidState'),
  };
  // The skeleton's hint line describes the orbit camera, which is not in use here.
  const hint = el('hint');
  const hintBefore = hint ? hint.innerHTML : '';
  if (hint) hint.innerHTML = 'przeciągnij myszą = rozejrzyj się · WSAD = chodzenie · SHIFT = bieg<br>'
    + 'E = zapłać · Q = rzuć kiełbasę · <span style="color:#9a8a4e">stój nieruchomo, a cię nie usłyszy</span>';

  let subTimer = 0;
  function say({ ru, pl, name }) {
    ui.who.textContent = name.full.toUpperCase();
    ui.ru.textContent = ru;
    ui.pl.textContent = pl;
    subTimer = 3.6;
  }
  function showPrompt(text) {
    ui.prompt.style.display = text ? 'block' : 'none';
    if (text) ui.prompt.textContent = text;
  }

  // ---- player ----
  const playerPos = new THREE.Vector3(0, 1.7, 22);
  let yaw = Math.PI, pitch = -0.04;
  camera.rotation.order = 'YXZ';
  function placeCamera() {
    camera.position.copy(playerPos);
    camera.rotation.y = yaw;
    camera.rotation.x = pitch;
  }
  placeCamera();

  // Look around by dragging. No pointer lock: inside an embedded frame it is often
  // refused, and a page that silently stops responding is worse than a drag.
  const cv = renderer.domElement;
  cv.style.touchAction = 'none';
  let dragging = false, lastX = 0, lastY = 0;
  cv.addEventListener('pointerdown', (e) => { if (!live) return; dragging = true; lastX = e.clientX; lastY = e.clientY; cv.setPointerCapture(e.pointerId); });
  cv.addEventListener('pointerup', (e) => { dragging = false; if (live) cv.releasePointerCapture(e.pointerId); });
  cv.addEventListener('pointermove', (e) => {
    if (!dragging || !live) return;
    yaw -= (e.clientX - lastX) * 0.0045;
    pitch = Math.max(-1.1, Math.min(0.75, pitch - (e.clientY - lastY) * 0.0035));
    lastX = e.clientX; lastY = e.clientY;
  });

  const keys = {};
  window.addEventListener('keydown', (e) => {
    if (!live) return;
    keys[e.code] = true;
    if (e.code === 'KeyE') tryPay();
    if (e.code === 'KeyQ') throwSausage();
    if (['KeyW', 'KeyA', 'KeyS', 'KeyD', 'Space'].includes(e.code)) e.preventDefault();
  });
  window.addEventListener('keyup', (e) => { keys[e.code] = false; });

  let money = 120;
  let noise = 0;
  let caughtTimer = 0;

  function caught() {
    if (caughtTimer > 0) return;
    caughtTimer = 2.2;
    ui.caught.style.display = 'flex';
  }

  // ---- the guards ----
  const V = (x, z) => new THREE.Vector3(x, 0, z);
  const posts = [
    new GuardPost({
      scene: world, variant: 'kaban',
      waypoints: [V(-4, 17), V(-4, -2), V(4, -10), V(4, 13)],
      onSay: say, onPrompt: showPrompt, onCaught: caught,
      onNoise: (n) => { noise = Math.min(100, noise + n); },
    }),
    new GuardPost({
      scene: world, variant: 'suchar',
      waypoints: [V(9, -18), V(-9, -22), V(-9, 2), V(9, -4)],
      onSay: say, onPrompt: showPrompt, onCaught: caught,
      onNoise: (n) => { noise = Math.min(100, noise + n); },
    }),
  ];

  function tryPay() {
    for (const p of posts) {
      if (p.state === 'shakedown' && money >= 40) {
        if (p.pay()) { money -= 40; ui.money.textContent = money; }
        return;
      }
    }
  }

  function throwSausage() {
    const dir = new THREE.Vector3(-Math.sin(yaw), 0, -Math.cos(yaw));
    const spot = playerPos.clone().addScaledVector(dir, 6);
    spot.y = 0;
    const s = new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.09, 0.09), flat(0x8a4232));
    s.position.copy(spot);
    s.position.y = 0.05;
    world.add(s);
    setTimeout(() => world.remove(s), 12000);
    let best = null, bestD = Infinity;
    for (const p of posts) {
      const d = p.dog.position.distanceTo(spot);
      if (d < bestD) { bestD = d; best = p; }
    }
    if (best) best.throwSausage(spot);
  }

  const clock = new THREE.Clock();

  function update() {
    const dt = Math.min(clock.getDelta(), 0.05);

    // Standing still is a real tactic here: he cannot hear a player who is not moving.
    const running = !!keys.ShiftLeft || !!keys.ShiftRight;
    const speed = running ? 3.4 : 1.9;
    const f = (keys.KeyW ? 1 : 0) - (keys.KeyS ? 1 : 0);
    const r = (keys.KeyD ? 1 : 0) - (keys.KeyA ? 1 : 0);
    const moving = f !== 0 || r !== 0;
    if (moving) {
      const len = Math.hypot(f, r);
      const fwd = new THREE.Vector3(-Math.sin(yaw), 0, -Math.cos(yaw));
      const right = new THREE.Vector3(Math.cos(yaw), 0, -Math.sin(yaw));
      playerPos.addScaledVector(fwd, (f / len) * speed * dt);
      playerPos.addScaledVector(right, (r / len) * speed * dt);
      playerPos.x = Math.max(-40, Math.min(40, playerPos.x));
      playerPos.z = Math.max(-40, Math.min(40, playerPos.z));
    }
    placeCamera();

    const player = { position: playerPos, moving, running };
    for (const p of posts) p.update(dt, player);

    const near = posts.reduce((a, b) =>
      a.guard.position.distanceTo(playerPos) < b.guard.position.distanceTo(playerPos) ? a : b);
    ui.state.textContent = (STATE_PL[near.state] || near.state)
      + '  ·  ' + near.guard.position.distanceTo(playerPos).toFixed(0) + ' m';

    if (subTimer > 0) {
      subTimer -= dt;
      if (subTimer <= 0) { ui.who.textContent = ''; ui.ru.textContent = ''; ui.pl.textContent = ''; }
    }
    if (caughtTimer > 0) {
      caughtTimer -= dt;
      if (caughtTimer <= 0) {
        ui.caught.style.display = 'none';
        playerPos.set(0, 1.7, 22);           // back to the car
      }
    }
    noise = Math.max(0, noise - 9 * dt);
    ui.noise.style.width = noise + '%';
  }

  // Leaving the raid: put the scene back exactly as it was handed over. Needed for the
  // scene switching in #12, and it keeps this module from being a one-way door.
  function stop() {
    if (!live) return;
    live = false;
    scene.remove(world);
    hud.remove();
    scene.background = previous.background;
    scene.fog = previous.fog;
    if (controls) controls.enabled = previous.controls;
    if (room) scene.add(room);
    if (hint) hint.innerHTML = hintBefore;
  }

  return { update, stop, posts, playerPos };
}
