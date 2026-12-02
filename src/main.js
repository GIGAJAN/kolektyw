// Entry point: sets up the renderer, the player and the places you can be in:
// the raid locations (listed in src/raid/locations.js) and the cellar (your base).
import * as THREE from 'three';
import { createPlayerControls } from './raid/playerControls.js';
import { createCellarView } from './cellar/cellarScene.js';
import { createViews } from './views.js';
import { createScrapyard } from './market/scrapyard.js';
import { RAID_LOCATIONS } from './raid/locations.js';
import { createRaidRuntime } from './raid/raidLocation.js';
import { DEBUG_SCENE } from './debug.js';
import { initAudio } from './audio/audio.js';

const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
renderer.setSize(window.innerWidth, window.innerHeight);
renderer.shadowMap.enabled = true; // the cellar uses real shadows (fire, sunlight)
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
document.body.appendChild(renderer.domElement);

// One player for every place. The list of walls is filled in by views.js
// with the walls of whichever place you're in.
const camera = new THREE.PerspectiveCamera(70, window.innerWidth / window.innerHeight, 0.1, 100);
initAudio(camera); // 3D sound: the listener rides on the camera (src/audio/audio.js)
const colliders = [];
const player = createPlayerControls(camera, colliders);

// ---- Scrapyard: a 2D screen opened from the cellar, plus the money counter ----
const scrapyard = createScrapyard();

// ---- Raids: every location in src/raid/locations.js, with the shared raid wiring ----
const raids = createRaidRuntime({
  camera, player, scrapyard,
  goHome: () => views.goTo('cellar'),
  isActive: (id) => views.active === id,
});
const places = {};
for (const location of RAID_LOCATIONS) places[location.id] = raids.build(location);

// ---- Base: the cellar ----
const cellarView = createCellarView(camera, {
  onDoor: () => views.goTo(RAID_LOCATIONS[0].id),
  isPlaying: () => player.isActive() && !scrapyard.isOpen,
});
const cellar = {
  ...cellarView,
  switchLabel: '🔦 Na wyprawę',
  switchTo: RAID_LOCATIONS[0].id,
  update(dt) {
    cellarView.update(dt);
    scrapyard.update();
    scrapyard.showButton(true); // you can go and sell from the cellar
    for (const { id } of RAID_LOCATIONS) places[id].showTravelButton?.(true, () => views.goTo(id)); // ...or pick a raid with its own button
  },
  onLeave() {
    cellarView.onLeave();
    scrapyard.showButton(false);
    for (const { id } of RAID_LOCATIONS) places[id].showTravelButton?.(false);
  },
};

// ?debug&scene=<id> in the address starts you straight in that location (handy for testing).
const startIn = places[DEBUG_SCENE] ? DEBUG_SCENE : RAID_LOCATIONS[0].id;
const views = createViews({ renderer, camera, player, colliders }, { ...places, cellar }, startIn);
