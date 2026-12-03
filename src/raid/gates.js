// Locked gates: a steel grate with a padlock across a doorway or a fence gap.
// You can't walk through (it has a collider) until you cut the padlock with
// bolt cutters (src/raid/tools.js). Cutting is a bit noisy ('raid:noise', kind 'gate').
//   makeGate(...)   builds the 3D grate and its collider (used by generator/assemble.js)
//   createGates(..) the E interaction: prompt, cutting, removing the grate
import * as THREE from 'three';
import { TOOL_RULES } from '../data/tools.js';
import { hasTool } from './tools.js';
import { playSnip } from './sounds/actionSounds.js';
import { CONTROLS } from '../data/controls.js';

const bar = new THREE.MeshStandardMaterial({ color: 0x5a3a26, roughness: 0.9 }); // rust
const lock = new THREE.MeshStandardMaterial({ color: 0xe0b25a, metalness: 0.7, roughness: 0.4, emissive: 0x000000 }); // brass

// A grate filling a gap `width` wide and `height` tall, centred at (x, z).
// alongX: the gap lies along the x axis (a wall running east-west).
export function makeGate({ x, z, alongX, width, height }) {
  const group = new THREE.Group();
  const T = 0.08;
  const add = (w, h, d, px, py, m = bar) => {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), m);
    mesh.position.set(px, py, 0);
    group.add(mesh);
    return mesh;
  };
  add(width, 0.07, T, 0, 0.1);
  add(width, 0.07, T, 0, height - 0.05);
  add(width, 0.07, T, 0, height / 2);
  for (let px = -width / 2 + 0.07; px <= width / 2 - 0.05; px += 0.18) add(0.04, height, T, px, height / 2);
  add(0.12, 0.09, 0.14, 0, height / 2 - 0.12, lock); // padlock
  group.position.set(x, 0, z);
  group.rotation.y = alongX ? 0 : Math.PI / 2;
  group.userData.isGate = true;
  const half = alongX ? [width / 2, 0.15] : [0.15, width / 2];
  const collider = new THREE.Box3(new THREE.Vector3(x - half[0], 0, z - half[1]), new THREE.Vector3(x + half[0], height, z + half[1]));
  return { group, collider, x, z };
}

// gates: [{ group, collider }]. colliders: the location's shared list (the collider is removed from it).
export function createGates({ camera, scene, colliders, isPlaying }) {
  const ray = new THREE.Raycaster();
  ray.far = TOOL_RULES.gateRange;
  const centre = new THREE.Vector2(0, 0);
  let gates = [];
  let aimed = null;

  const label = document.createElement('div');
  label.style.cssText = 'position:fixed;left:0;right:0;top:calc(50% + 28px);text-align:center;display:none;' +
    'color:#ece6d4;font:bold 14px monospace;text-shadow:0 0 6px #000;pointer-events:none;';
  document.body.appendChild(label);
  const show = (text) => { label.textContent = text; label.style.display = text ? 'block' : 'none'; };

  window.addEventListener('keydown', (e) => {
    if (e.code !== CONTROLS.use.code || e.repeat || !aimed || !isPlaying() || !hasTool('bolt_cutters')) return;
    playSnip(scene);
    window.dispatchEvent(new CustomEvent('raid:noise', { detail: { kind: 'gate', amount: TOOL_RULES.cutNoise } }));
    const i = colliders.indexOf(aimed.collider);
    if (i >= 0) colliders.splice(i, 1);
    aimed.group.removeFromParent();
    gates = gates.filter((g) => g !== aimed);
    aimed = null;
    show('Kłódka puściła.');
    setTimeout(() => { if (!aimed) show(''); }, 1500);
  });

  function find() {
    ray.setFromCamera(centre, camera);
    const hit = ray.intersectObjects(scene.children, true).find((h) => !h.object.isSprite && h.object.material?.depthWrite !== false);
    let obj = hit?.object;
    while (obj && !obj.userData.isGate) obj = obj.parent;
    return obj ? gates.find((g) => g.group === obj) ?? null : null;
  }

  return {
    start(list) { gates = [...list]; aimed = null; },
    update() {
      aimed = isPlaying() && gates.length ? find() : null;
      if (aimed) show(hasTool('bolt_cutters') ? `[${CONTROLS.use.label}] Przetnij kłódkę (zrobi hałas)` : 'Zamknięte — potrzebne nożyce do prętów');
      else if (label.textContent !== 'Kłódka puściła.') show('');
    },
    stop() { gates = []; aimed = null; show(''); },
  };
}
