// Entry point: sets up the renderer, the player and the places you can be in:
// the raid locations (listed in src/raid/locations.js) and the cellar (your base).
import * as THREE from 'three';
import { createPlayerControls } from './raid/playerControls.js';
import { createCellarView } from './cellar/cellarScene.js';
import { createCourtyard } from './cellar/courtyard.js';
import { createViews } from './views.js';
import { createScrapyard } from './market/scrapyard.js';
import { RAID_LOCATIONS } from './raid/locations.js';
import { createRaidRuntime } from './raid/raidLocation.js';
import { DEBUG_SCENE } from './debug.js';
import { state } from './state.js';
import { RAID } from './data/raid.js';
import { initAudio } from './audio/audio.js';
import { startAcoustics } from './audio/acoustics/index.js';
import { initTitleScreen } from './ui/titleScreen.js';
import { startNetAvatars } from './net/avatars.js';
import { createNetBadge } from './net/lobby.js';
import { startSharedCellar } from './net/sharedCellar.js';
import { depot2 } from './raid/depot2/depot2Location.js';
import { startPlayerBody } from './raid/playerBody.js';
import { startFullscreenKey } from './ui/altEnter.js';
import { startWorldClock } from './world/clock.js';
import { setDebugContext } from './ui/debugMenu.js';
import { startClockHud } from './ui/clockHud.js';
import { exposeTestHooks } from './testHooks.js';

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
if (DEBUG_SCENE === 'depot2') places.depot2 = raids.build(depot2); // the new depot is built beside the old one (#311): debug only, not on the cellar map

// ---- Base: the cellar ----
const cellarView = createCellarView(camera, {
  onDoor: () => views.goTo('courtyard'), // the door leads up to the courtyard; raids start from the map
  locations: RAID_LOCATIONS, // the map on the cellar wall lists these
  goTo: (id) => views.goTo(id),
  calls: scrapyard.calls, // the landline phone opens the scrapyard / pawnshop / garage
  isPlaying: () => player.isActive() && !scrapyard.isOpen,
});
const cellar = {
  ...cellarView,
  update(dt) {
    cellarView.update(dt);
    scrapyard.update();
  },
  onLeave() {
    cellarView.onLeave();
    scrapyard.closeAll();
  },
};

// ---- The courtyard with the space elevator build site (#88), reached through the cellar's main door ----
const courtyard = createCourtyard(camera, {
  goTo: (id) => views.goTo(id),
  isPlaying: () => player.isActive() && !scrapyard.isOpen,
});

// ?debug&scene=<id> in the address starts you straight in that location (handy for testing).
const allPlaces = { ...places, cellar, courtyard };
const startIn = allPlaces[DEBUG_SCENE] ? DEBUG_SCENE : 'cellar'; // the game starts at home, in the cellar
// Skipping the trip skips the night-only rule too: start a night-only place at its opening hour.
const night = RAID.nightOnly[startIn];
if (night && state.minutes < night.from && state.minutes >= night.to) state.minutes = night.from;
const views = createViews({ renderer, camera, player, colliders }, allPlaces, startIn);

// Your own body in first person: legs, arms, the flashlight in your hand (src/raid/playerBody.js).
startPlayerBody({ camera, player, views });

// One world clock for every place: it runs while you play, travel and sleep jump it forward (src/world/clock.js).
startWorldClock({ views, isPlaying: () => player.isActive() && !scrapyard.isOpen });
startClockHud({ views }); // the watch with the date, in every view (src/ui/clockHud.js)

setDebugContext({ views, places: allPlaces }); // the pause screen's debug / cheat menu (src/ui/debugMenu.js)
exposeTestHooks({ camera, player, colliders, views, places: allPlaces }); // window.__z for browser tests, ?debug only (src/testHooks.js)

// Echo and muffling measured from the place around you (#184, docs/ACOUSTICS.md).
startAcoustics({ views, camera });

// Playing with friends (src/net/): their figures, one shared cellar, and the room badge.
startNetAvatars({ camera, player, views, places: allPlaces, colliders });
startSharedCellar(); // in a room, the host's cellar is everyone's hub
createNetBadge();

// The title screen on top of the first view (skipped with ?debug); also applies the saved settings.
initTitleScreen({ camera });
startFullscreenKey(); // Alt+Enter toggles fullscreen
