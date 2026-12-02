// Entry point: sets up the renderer and the places you can be in:
// the test room (raid) and the cellar (your base). A button switches between them.
// Later milestones will replace the test room with real raid levels.
import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { createBoilerRoom } from './testRoom/boilerRoom.js';
import { createCellarView } from './cellar/cellarScene.js';
import { createExtraction } from './raid/extraction.js';
import { createViews } from './views.js';

const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
renderer.setSize(window.innerWidth, window.innerHeight);
renderer.shadowMap.enabled = true; // the cellar uses real shadows (fire, sunlight)
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
document.body.appendChild(renderer.domElement);

// ---- Raid: the test boiler room ----
const scene = new THREE.Scene();
const fogColor = 0x2b2d27; // dusty greenish grey, like damp concrete
scene.background = new THREE.Color(fogColor);
scene.fog = new THREE.Fog(fogColor, 7, 26);

const camera = new THREE.PerspectiveCamera(70, window.innerWidth / window.innerHeight, 0.1, 100);
camera.position.set(-0.5, 1.7, 5.5); // roughly eye height of a person

// Temporary mouse camera so you can look around; M1 replaces it with WASD + mouse look.
const controls = new OrbitControls(camera, renderer.domElement);
controls.target.set(-1.6, 1.8, -2.5);
controls.enableDamping = true;
controls.maxDistance = 10; // keep the camera inside the room
controls.maxPolarAngle = Math.PI * 0.55; // don't dive under the floor
controls.update();

scene.add(createBoilerRoom());

// Exit marker just inside the doorway at the back of the boiler room.
const extraction = createExtraction({
  position: new THREE.Vector3(3, 0, -6.6),
  onExtract: () => views.goTo('cellar'),
});
scene.add(extraction.object);
extraction.makeClickable(renderer.domElement, camera, () => views.active === 'raid');

const raidView = {
  scene, camera, controls,
  toneMapping: THREE.NoToneMapping,
  hint: 'Przeciągnij myszką, żeby się rozejrzeć · kółko = przybliż · kliknij zielone WYJŚCIE, żeby wrócić do piwnicy',
  switchLabel: '🔥 Do piwnicy',
  switchTo: 'cellar',
  onLeave: () => extraction.cancel(),
  update(dt) {
    controls.update();
    extraction.update(dt, camera.position); // later: the player's position instead of the camera
  },
};

// ---- Base: the cellar ----
const cellarView = {
  ...createCellarView(renderer, { onDoor: () => views.goTo('raid') }),
  hint: 'Przeciągnij myszką, żeby się rozejrzeć · kółko = przybliż · kliknij drzwi, żeby wyjść na wyprawę',
  switchLabel: '🔦 Na wyprawę',
  switchTo: 'raid',
};

const views = createViews(renderer, { raid: raidView, cellar: cellarView }, 'raid');
