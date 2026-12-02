// Entry point: sets up the renderer, the player and the places you can be in:
// the test room (raid) and the cellar (your base). A button switches between them.
// Later milestones will replace the test room with real raid levels.
import * as THREE from 'three';
import { createBoilerRoom } from './testRoom/boilerRoom.js';
import { createPlayerControls } from './raid/playerControls.js';
import { createCellarView } from './cellar/cellarScene.js';
import { createExtraction } from './raid/extraction.js';
import { createViews } from './views.js';

const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
renderer.setSize(window.innerWidth, window.innerHeight);
renderer.shadowMap.enabled = true; // the cellar uses real shadows (fire, sunlight)
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
document.body.appendChild(renderer.domElement);

// One player for every place. The list of walls is filled in by views.js
// with the walls of whichever place you're in.
const camera = new THREE.PerspectiveCamera(70, window.innerWidth / window.innerHeight, 0.1, 100);
const colliders = [];
const player = createPlayerControls(camera, colliders);

// ---- Raid: the test boiler room ----
const scene = new THREE.Scene();
const fogColor = 0x2b2d27; // dusty greenish grey, like damp concrete
scene.background = new THREE.Color(fogColor);
scene.fog = new THREE.Fog(fogColor, 7, 26);

const room = createBoilerRoom();
scene.add(room);

// Exit ring just inside the doorway at the back of the boiler room.
const extraction = createExtraction({
  position: new THREE.Vector3(3, 0, -6.6),
  onExtract: () => views.goTo('cellar'),
});
scene.add(extraction.object);

const raid = {
  scene,
  colliders: room.userData.colliders,
  // Start near the front wall, facing the boiler.
  spawn: { position: new THREE.Vector3(-0.5, 0, 5.5), lookAt: new THREE.Vector3(-1.6, 1.8, -2.5) },
  toneMapping: THREE.NoToneMapping,
  switchLabel: '🔥 Do piwnicy',
  switchTo: 'cellar',
  onLeave: () => extraction.cancel(),
  update(dt) {
    extraction.update(dt, camera.position);
  },
};

// ---- Base: the cellar ----
const cellar = {
  ...createCellarView(camera, { onDoor: () => views.goTo('raid') }),
  switchLabel: '🔦 Na wyprawę',
  switchTo: 'raid',
};

const views = createViews({ renderer, camera, player, colliders }, { raid, cellar }, 'raid');
