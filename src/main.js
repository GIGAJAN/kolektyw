// Entry point: sets up the renderer, the player and the places you can be in:
// the test building (raid), the railway depot (night raid with guards) and the
// cellar (your base). Later milestones will add more raid locations.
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
import { advanceDay } from './market/prices.js';
import { coolDownHeat } from './cellar/heat.js';
import { createDepot } from './raid/depot.js';
import { createRaidTimer, flashlightStrength } from './raid/raidTimer.js';
import { createFlashlight } from './raid/flashlight.js';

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
let headingHome = false; // so pressing E twice during the fade doesn't count two nights
function driveHome() {
  if (headingHome) return;
  headingHome = true;
  setTimeout(() => (headingHome = false), 1000);
  bag.unloadToCellar();
  advanceDay(); // a raid takes the night: tomorrow the scrapyard has new prices
  coolDownHeat(); // ...and the neighbours have calmed down a bit
  views.goTo('cellar');
}
// Raid time: a watch and a flashlight battery. When it runs out you're sent
// home (for now with everything in the bag; losing part of it is #28).
const timer = createRaidTimer({ onTimeUp: driveHome });
// One flashlight per raid scene; it drains with the timer.
function raidTick(dt, flashlight) {
  if (!timer.running) timer.start(); // the clock starts when you arrive
  timer.update(dt, player.isActive()); // and waits while the game is paused
  flashlight.update(dt, camera, flashlightStrength(timer.battery(), flashlight.time));
}
const raidFlashlight = createFlashlight(scene);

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
    timer.stop();
    raidFlashlight.off();
  },
  update(dt) {
    raidTick(dt, raidFlashlight);
    bag.show(true); // the bag readout belongs to the raid HUD only
    scrapyard.update();
    extraction.update(dt, camera.position);
    pickup.update();
    // Only offer "[E] Odjedź" while you're playing, not on the pause screen.
    if (player.isActive()) carUse.update();
    else carUse.reset();
  },
};

// ---- Raid: the railway depot (Noze-w-zupie's guards and dogs, at night) ----
const depot = createDepot({ camera, player, isPlaying: () => views.active === 'depot' && player.isActive() });
const depotPickup = createPickupSystem(camera, depot.scene, depot.pickups, bag, () => views.active === 'depot' && player.isActive());
const depotCarUse = createInteraction(camera, depot.car, { text: 'Odjedź do piwnicy', onUse: driveHome, maxDistance: 3 });
const depotFlashlight = createFlashlight(depot.scene);
const depotPlace = {
  ...depot,
  switchLabel: '🔥 Do piwnicy',
  switchTo: 'cellar',
  update(dt) {
    raidTick(dt, depotFlashlight);
    depot.update(dt);
    bag.show(true);
    scrapyard.update();
    depotPickup.update();
    if (player.isActive()) depotCarUse.update();
    else depotCarUse.reset();
  },
  onLeave() {
    depot.onLeave();
    depotPickup.reset();
    depotCarUse.reset();
    bag.show(false);
    timer.stop();
    depotFlashlight.off();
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
    depot.showTravelButton(true, () => views.goTo('depot')); // ...or pick the depot raid
  },
  onLeave() {
    cellarView.onLeave();
    scrapyard.showButton(false);
    depot.showTravelButton(false);
  },
};

// ?scene=depot in the address starts you straight in the depot (handy for testing it).
const startIn = new URLSearchParams(location.search).get('scene') === 'depot' ? 'depot' : 'raid';
const views = createViews({ renderer, camera, player, colliders }, { raid, cellar, depot: depotPlace }, startIn);
