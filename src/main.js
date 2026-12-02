// Entry point: sets up the renderer, the player and the places you can be in:
// the test building (raid) and the cellar (your base). A button switches between them.
// Later milestones will replace the test building with real raid levels.
import * as THREE from 'three';
import { createTestBuilding } from './raid/testBuilding.js';
import { createPlayerControls } from './raid/playerControls.js';
import { createPickupSystem } from './raid/pickup.js';
import { createBag } from './raid/bag.js';
import { createCellarView } from './cellar/cellarScene.js';
import { createExtraction } from './raid/extraction.js';
import { createViews } from './views.js';
import { createInteraction } from './interact.js';
import { createScrapyard } from './market/scrapyard.js';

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

// ---- Raid: the test building (boiler room, two side rooms with cables, yard with your car) ----
const scene = new THREE.Scene();
const fogColor = 0x2b2d27; // dusty greenish grey, like damp concrete
scene.background = new THREE.Color(fogColor);
scene.fog = new THREE.Fog(fogColor, 7, 26);

const building = createTestBuilding();
scene.add(building.group);

// What you carry on this raid; it goes to the cellar when you get out.
const bag = createBag();

// Getting out: walk to your car in the yard and press E. Everything in the
// bag goes to the cellar. The green glow and sign just show where the car is.
function driveHome() {
  bag.unloadToCellar();
  views.goTo('cellar');
}
const carUse = createInteraction(camera, building.car, { text: 'Odjedź do piwnicy', onUse: driveHome, maxDistance: 3 });
const extraction = createExtraction({
  position: building.car.getWorldPosition(new THREE.Vector3()),
  onExtract: driveHome,
  walkIn: false,
});
scene.add(extraction.object);

// Look at a cable and press E. Only while you're on the raid and playing.
const pickup = createPickupSystem(camera, scene, building.pickups, bag, () => views.active === 'raid' && player.isActive());

const raid = {
  scene,
  colliders: building.colliders,
  // Start near the front wall, facing the boiler.
  spawn: { position: new THREE.Vector3(-0.5, 0, 5.5), lookAt: new THREE.Vector3(-1.6, 1.8, -2.5) },
  toneMapping: THREE.NoToneMapping,
  switchLabel: '🔥 Do piwnicy',
  switchTo: 'cellar',
  onLeave: () => {
    extraction.cancel();
    pickup.reset();
    carUse.reset();
    bag.show(false);
  },
  update(dt) {
    bag.show(true); // the bag readout belongs to the raid HUD only
    scrapyard.update();
    extraction.update(dt, camera.position);
    pickup.update();
    // Only offer "[E] Odjedź" while you're playing, not on the pause screen.
    if (player.isActive()) carUse.update();
    else carUse.reset();
  },
};

// ---- Scrapyard: a 2D screen opened from the cellar, plus the money counter ----
const scrapyard = createScrapyard();

// ---- Base: the cellar ----
const cellarView = createCellarView(camera, {
  onDoor: () => views.goTo('raid'),
  isPlaying: () => player.isActive() && !scrapyard.isOpen,
});
const cellar = {
  ...cellarView,
  switchLabel: '🔦 Na wyprawę',
  switchTo: 'raid',
  update(dt) {
    cellarView.update(dt);
    scrapyard.update();
    scrapyard.showButton(true); // you can go and sell from the cellar
  },
  onLeave() {
    cellarView.onLeave();
    scrapyard.showButton(false);
  },
};

const views = createViews({ renderer, camera, player, colliders }, { raid, cellar }, 'raid');
