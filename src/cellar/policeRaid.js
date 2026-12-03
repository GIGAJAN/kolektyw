// The militia raid scene in the cellar (#29): knocking, the door bursts, three officers
// walk in with flashlights sweeping the room, then a panel lists what they took.
// Boxes and cylinders only, no violence: the officers are faceless grey figures.
// Usage in the cellar scene: const police = createPoliceRaid(scene, camera, door, anchor);
// police.update(dt) every frame (returns true while the scene is running, so the
// cellar should freeze everything else), police.reset() when leaving the cellar.
import * as THREE from 'three';
import { playUI, makeBuffer, noise, env } from '../audio/audio.js';
import { POLICE_SCENE as S } from '../data/police.js';
import { raidDue, carryOutRaid } from './police.js';
import { ROOM, DOOR } from './room.js';
import { CONTROLS } from '../data/controls.js';

const TAU = Math.PI * 2;
const lowpass = (a) => { let y = 0; return (x) => (y += a * (x - y)); };

// ---- Sounds, built on first use ----
const sounds = {};
function sound(name) {
  if (sounds[name]) return sounds[name];
  let b = null;
  if (name === 'knock') { // a dull knuckle thump on wood
    const lp = lowpass(0.12);
    b = makeBuffer(0.22, (t) => (Math.sin(TAU * 95 * t) * 0.8 + lp(noise()) * 0.7) * env(t, 0.003, 0.04));
  } else if (name === 'bang') { // the door giving way: a heavy thud plus splintering
    const lp = lowpass(0.2), hp = lowpass(0.6);
    b = makeBuffer(0.9, (t) => {
      const n = noise();
      return (Math.sin(TAU * 55 * t) * 1.0 * env(t, 0.004, 0.12) + lp(n) * 0.8 * env(t, 0.004, 0.2) + (n - hp(n)) * 0.5 * env(t, 0.01, 0.07)) * 0.9;
    });
  } else if (name === 'murmur') { // radio chatter nobody can understand
    const lp = lowpass(0.1);
    let ph = 0;
    b = makeBuffer(2.5, (t) => {
      const talk = Math.max(0, Math.sin(TAU * 3.1 * t) * Math.sin(TAU * 1.3 * t + 1));
      ph += (TAU * (140 + 60 * Math.sin(TAU * 2.2 * t))) / 22050;
      return (lp(noise()) * 0.6 + Math.sin(ph) * 0.15) * talk * Math.min(1, t / 0.1) * Math.min(1, (2.5 - t) / 0.3);
    });
  } else if (name === 'steps') { // boots on concrete
    const lp = lowpass(0.15);
    b = makeBuffer(0.2, (t) => lp(noise()) * env(t, 0.003, 0.035) * 0.9);
  }
  if (b) sounds[name] = b;
  return b;
}

const mat = (color, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.9, ...extra });

// One officer: dark trousers, grey-green coat, cap, a faceless grey head, a flashlight with a beam.
function createOfficer() {
  const g = new THREE.Group();
  const add = (geo, m, x, y, z, parent = g) => {
    const mesh = new THREE.Mesh(geo, m);
    mesh.position.set(x, y, z);
    mesh.castShadow = true;
    parent.add(mesh);
    return mesh;
  };
  const dark = mat(0x2b2d27), coat = mat(0x4a4f3f), skin = mat(0x8f8d84);
  add(new THREE.BoxGeometry(0.2, 0.85, 0.22), dark, -0.12, 0.43, 0);
  add(new THREE.BoxGeometry(0.2, 0.85, 0.22), dark, 0.12, 0.43, 0);
  add(new THREE.BoxGeometry(0.52, 0.62, 0.3), coat, 0, 1.15, 0);
  add(new THREE.BoxGeometry(0.14, 0.58, 0.16), coat, -0.34, 1.12, 0);
  const arm = add(new THREE.BoxGeometry(0.14, 0.14, 0.5), coat, 0.34, 1.2, 0.2);
  add(new THREE.CylinderGeometry(0.1, 0.12, 0.2, 8), skin, 0, 1.58, 0);
  add(new THREE.CylinderGeometry(0.15, 0.16, 0.1, 8), dark, 0, 1.72, 0);
  add(new THREE.BoxGeometry(0.2, 0.03, 0.12), dark, 0, 1.68, 0.14); // cap peak
  // Flashlight in the raised hand, beam along +z of the arm pivot.
  const pivot = new THREE.Group();
  pivot.position.set(0.34, 1.25, 0.4);
  g.add(pivot);
  add(new THREE.CylinderGeometry(0.035, 0.035, 0.18, 8), dark, 0, 0, 0.05, pivot).rotation.x = Math.PI / 2;
  const light = new THREE.SpotLight(0xffe3a8, 14, 12, 0.32, 0.5, 1.4);
  pivot.add(light);
  const target = new THREE.Object3D();
  target.position.set(0, 0, 5);
  pivot.add(target);
  light.target = target;
  const cone = new THREE.Mesh(
    new THREE.CylinderGeometry(0.03, 1.5, 5, 14, 1, true),
    new THREE.MeshBasicMaterial({ color: 0xffe3a8, transparent: true, opacity: 0.07, side: THREE.DoubleSide, depthWrite: false, blending: THREE.AdditiveBlending }),
  );
  cone.rotation.x = -Math.PI / 2; // tip at the flashlight, opening along +z
  cone.position.z = 2.5;
  pivot.add(cone);
  g.userData = { pivot, arm };
  return g;
}

// door: the cellar's door group (hidden while it's "broken").
export function createPoliceRaid(scene, camera, door) {
  const root = new THREE.Group();
  root.visible = false;
  scene.add(root);

  // Splintered planks on the floor, left behind by the door.
  const planks = new THREE.Group();
  const wood = mat(0x5a4632);
  for (let i = 0; i < 5; i++) {
    const p = new THREE.Mesh(new THREE.BoxGeometry(0.1, 0.03, 0.5 + Math.random() * 0.4), wood);
    p.position.set(ROOM.w / 2 - 0.7 - Math.random() * 0.7, 0.02, DOOR.z + (Math.random() - 0.5) * 1.2);
    p.rotation.y = Math.random() * 3;
    planks.add(p);
  }
  root.add(planks);

  // Light flooding in from the corridor when the door goes.
  const corridor = new THREE.PointLight(0xffe3a8, 0, 8);
  corridor.position.set(ROOM.w / 2 + 0.8, 1.4, DOOR.z);
  root.add(corridor);

  const officers = [];
  for (let i = 0; i < S.officers; i++) {
    const o = createOfficer();
    o.visible = false;
    root.add(o);
    officers.push(o);
  }
  // Where each officer ends up (x, z), and the angle they face at the start.
  const stops = [[1.6, DOOR.z - 0.2], [2.4, DOOR.z - 1.6], [2.2, DOOR.z + 1.3]].slice(0, S.officers);

  // ---- HUD: black bars, a caption, and the summary panel ----
  const hud = document.createElement('div');
  hud.style.cssText = 'position:fixed;inset:0;display:none;pointer-events:none;z-index:6;font:bold 18px monospace;color:#e8dfc8;text-shadow:0 0 8px #000;';
  hud.innerHTML = '<div style="position:absolute;left:0;right:0;top:0;height:9%;background:#000"></div>' +
    '<div style="position:absolute;left:0;right:0;bottom:0;height:9%;background:#000"></div>' +
    '<div data-cap style="position:absolute;left:0;right:0;bottom:13%;text-align:center"></div>';
  const cap = hud.querySelector('[data-cap]');
  const panel = document.createElement('div');
  panel.style.cssText = 'position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);width:min(440px,88vw);padding:18px 22px;' +
    'background:#26221b;border:2px solid #5a4632;color:#e8dfc8;font:14px/1.5 monospace;text-shadow:none;display:none;pointer-events:auto;';
  hud.appendChild(panel);
  document.body.appendChild(hud);

  let time = -1;   // seconds since the start; -1 = not running
  let phase = 0;   // 0 knocking, 1 door gone, 2 summary open
  let done = false;
  let knocked = 0, shouted = false, murmured = false, stepClock = 0;
  const spawn = { x: 2.4, z: 2.4 };
  const play = (name, volume = 1, rate = 1) => playUI(sound(name), { volume, rate, scene });
  const tension = (value) => window.dispatchEvent(new CustomEvent('raid:tension', { detail: { source: 'police', level: value, value } }));

  function start() {
    time = 0; phase = 0; knocked = 0; shouted = false; murmured = false; done = false;
    door.visible = true; planks.visible = false;
    hud.style.display = 'block'; panel.style.display = 'none'; cap.textContent = '';
    camera.position.set(spawn.x, camera.position.y, spawn.z);
    camera.lookAt(ROOM.w / 2, 1.2, DOOR.z); // you turn to the door
    root.visible = true;
    tension(0.6);
  }

  function close() {
    time = -1;
    door.visible = true; root.visible = false; planks.visible = true;
    for (const o of officers) o.visible = false;
    corridor.intensity = 0;
    hud.style.display = 'none';
    removeEventListener('keydown', onKey);
    tension(0);
  }
  const onKey = (e) => { if ([CONTROLS.use.code, 'Enter', 'Space'].includes(e.code)) { e.preventDefault(); close(); } };

  function openSummary() {
    phase = 2;
    const r = carryOutRaid(); // takes the stuff, cools Heat, autosaves
    cap.textContent = '';
    const lines = [...r.items.map((i) => `${i.count}× ${i.name}`), ...r.metals.map((m) => `${m.kg} kg ${m.name}`)];
    panel.innerHTML = '<div style="color:#e0b25a;font-size:17px;font-weight:bold;margin-bottom:8px">Rewizja milicji</div>' +
      (lines.length
        ? '<div>Zabrali jako „dowody w sprawie”:</div><div style="margin:6px 0 8px;color:#ff8a6a">' + lines.join('<br>') + '</div>'
        : '<div style="margin:6px 0 8px">Nic nie znaleźli i poszli. Tym razem się udało.</div>') +
      (r.safeMetals ? '<div style="color:#9fdc7a;margin-bottom:8px">Metale szlachetne w zamkniętych metalowych szafkach przetrwały.</div>' : '') +
      '<div style="opacity:.8">Sąsiedzi się uspokoili: Heat mocno spadł. Następnym razem palcie mniej.</div>' +
      `<div style="margin-top:10px;opacity:.7;font-size:12px">[${CONTROLS.use.label}] Zamknij</div>`;
    panel.style.display = 'block';
    addEventListener('keydown', onKey);
    tension(0.2);
  }

  return {
    get running() { return time >= 0; },
    // Returns true while the scene is running.
    update(dt) {
      if (time < 0) {
        if (raidDue()) start();
        else return false;
      }
      if (phase === 2) return true; // waiting for the player to close the panel
      time += dt;
      camera.position.x = spawn.x; camera.position.z = spawn.z; // you stand frozen, but can still look around

      if (phase === 0) {
        if (knocked < S.knocks.length && time >= S.knocks[knocked]) { play('knock', 1.2, 0.95 + knocked * 0.03); knocked++; }
        if (!shouted && time >= S.shout) { shouted = true; cap.textContent = '„Milicja! Otwierać!”'; play('murmur', 0.5); }
        if (time >= S.burst) { // the door goes
          phase = 1;
          door.visible = false; planks.visible = true;
          corridor.intensity = 9;
          play('bang', 1.4);
          cap.textContent = '';
          tension(0.9);
          officers.forEach((o) => { o.visible = true; o.position.set(ROOM.w / 2 + 0.9, 0, DOOR.z); o.rotation.y = -Math.PI / 2; });
        }
        return true;
      }

      // phase 1: officers walk in and sweep their beams
      const u = Math.min(1, (time - S.burst) / (S.walkEnd - S.burst));
      const ease = 1 - (1 - u) ** 2;
      corridor.intensity = 9 * Math.max(0, 1 - u * 1.4);
      officers.forEach((o, i) => {
        const [sx, sz] = stops[i];
        o.position.x = ROOM.w / 2 + 0.9 + (sx - (ROOM.w / 2 + 0.9)) * ease;
        o.position.z = DOOR.z + (sz - DOOR.z) * ease;
        o.position.y = u < 1 ? Math.abs(Math.sin(time * 6 + i)) * 0.03 : 0; // a little walking bob
        // Face the room, then sweep left and right.
        o.rotation.y = -Math.PI / 2 + Math.sin(time * 1.1 + i * 2) * 0.7 * (0.4 + u * 0.6);
        o.userData.pivot.rotation.x = 0.15 + Math.sin(time * 1.7 + i) * 0.12; // beam tilts up and down
      });
      stepClock -= dt;
      if (u < 1 && stepClock <= 0) { stepClock = 0.4; play('steps', 0.8, 0.9 + Math.random() * 0.2); }
      if (!murmured && u > 0.4) { murmured = true; play('murmur', 0.6); cap.textContent = '„Rewizja. Nie ruszać się.”'; }
      if (time >= S.confiscate) openSummary();
      return true;
    },
    reset() { if (time >= 0) close(); },
  };
}
