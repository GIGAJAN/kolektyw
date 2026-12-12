// Depot 6, stage 3 skeleton (#376, docs/DEPOT6_BUILD.md): depot2's terrain, old tracks, station and wagon graveyard,
// plus the new ground, roads, fences with gates and trees (ground6.js) and the buildings (shells.js).
// No works hall, warehouse yard, office, loot, guards or train yet: those come in later stages.
import * as THREE from 'three';
import { TORCH_TONE } from '../../data/flashlight.js';
import { attachSky } from '../../world/sky.js';
import { parkVehicle } from '../exits.js';
import { DEBUG } from '../../debug.js';
import { buildTrackLayout } from '../depot2/trackLayout.js';
import { createTerrain, waterZones } from '../depot2/terrain.js';
import { createTracks } from '../depot2/tracks.js';
import { createStation } from '../depot2/station.js';
import { createGraveyard } from '../depot2/graveyard.js';
import { createPerf } from '../depot2/perf.js';
import { waterDepthAt } from '../water.js';
import { MAP, FOG, PERF } from '../../data/depot2.js';
import { TRACKS as TRACKS6 } from '../../data/depot6/tracks.js';
import { createGround6 } from './ground6.js';
import { buildShells } from './shells.js';

// Your vehicle waits on the outer road's east side, up north (the thicket); the spawn is set separately below.
const CAR = { x: 34.5, z: 146, toward: { x: 31.5, z: 140 } };
const EXITS = {
  bicycle: { ...CAR, rot: Math.PI / 2 + 0.4 },
  lada: { ...CAR, rot: Math.PI / 2 + 0.9 },
  uaz: { ...CAR, rot: Math.PI / 2 + 0.9 },
};
const GATE_SPAWN = { x: 31.5, z: 33 };   // outside the east gate, looking west into the works

// ?debug&at=x,z puts you there, looking north (+z), so any corner can be checked quickly.
function atFromUrl() {
  if (!DEBUG) return null;
  const v = new URLSearchParams(location.search).get('at');
  const [x, z] = (v ?? '').split(',').map(Number);
  return Number.isFinite(x) && Number.isFinite(z) ? { x, z } : null;
}

// Only the old tracks (depot6 marks them old: true); the new siding, hall and shed tracks are stage 4.
function oldLayout(layout) {
  const keep = new Set(TRACKS6.filter((t) => t.old).map((t) => t.id));
  const z3b = layout.turnouts.find((t) => t.id === 'Z3b');
  return {
    ...layout,
    tracks: layout.tracks.filter((t) => keep.has(t.id)).map((t) => (t.id === 'goods' ? { ...t, points: t.points.filter((p) => p.x >= z3b.x - 0.01) } : t)),
    turnouts: layout.turnouts.filter((t) => t.id !== 'Z4'),
  };
}

export function createDepot6({ camera, player, isPlaying = () => true }) {
  const scene = new THREE.Scene();
  scene.background = new THREE.Color(FOG.sky);
  scene.fog = new THREE.Fog(FOG.color, FOG.near, FOG.far);
  scene.userData.acoustics = { default: 'concrete', ground: 'gravel', outdoor: true };
  const colliders = [];

  scene.add(new THREE.AmbientLight(0x6b7a6b, 0.5));
  // The moon, as in depot2: its 60 x 60 m shadow square follows you.
  const moon = new THREE.DirectionalLight(0x9fb0c0, 0.35);
  moon.userData.castsShadow = true;
  const S = PERF.moonSquare;
  Object.assign(moon.shadow.camera, { left: -S, right: S, top: S, bottom: -S, near: 1, far: 140 });
  moon.shadow.mapSize.set(PERF.moonMap, PERF.moonMap);
  moon.shadow.bias = -0.0006;
  moon.shadow.normalBias = 0.04;
  moon.shadow.autoUpdate = false;
  const moonAt = new THREE.Vector3(1e6, 0, 1e6);
  scene.add(moon, moon.target);
  let moonOn = false;

  const layout = oldLayout(buildTrackLayout());
  const terrain = createTerrain({ scene, colliders, withPits: false });
  createTracks({ scene, layout, colliders });
  const station = createStation({ scene, colliders });
  const graveyard = createGraveyard({ scene, colliders, garages: false });
  const ground = createGround6({ scene, colliders });
  const shells = buildShells({ scene, colliders });
  const zones = [station.zone, graveyard.zone, ...ground.zones, ...shells.zones];

  // Invisible walls round the map edge so you can't walk off into the fog.
  for (const [x0, x1, z0, z1] of [[MAP.minX, MAP.maxX, MAP.minZ - 1, MAP.minZ], [MAP.minX, MAP.maxX, MAP.maxZ, MAP.maxZ + 1],
    [MAP.minX - 1, MAP.minX, MAP.minZ, MAP.maxZ], [MAP.maxX, MAP.maxX + 1, MAP.minZ, MAP.maxZ]]) {
    colliders.push(new THREE.Box3(new THREE.Vector3(x0, 0, z0), new THREE.Vector3(x1, 3, z1)));
  }

  const car = new THREE.Group();
  scene.add(car);
  const spawnAt = { position: new THREE.Vector3(), lookAt: new THREE.Vector3() };
  const at = atFromUrl();
  const parkExit = () => {
    parkVehicle({ car, spots: EXITS, spawn: spawnAt, colliders });
    car.traverse((o) => { if (o.isMesh) { o.castShadow = true; o.receiveShadow = true; } });
    // The vehicle only decides which model stands there; you start at the gate (or at ?at=x,z, facing north).
    if (at) { spawnAt.position.set(at.x, 0, at.z); spawnAt.lookAt.set(at.x, 1.6, at.z + 10); }
    else { spawnAt.position.set(GATE_SPAWN.x, 0, GATE_SPAWN.z); spawnAt.lookAt.set(GATE_SPAWN.x - 12, 1.6, GATE_SPAWN.z); }
  };
  parkExit();

  const sky = attachSky(scene, { camera, outdoor: true, moon, stealth: true });
  const perf = createPerf(scene);
  const pickups = new Set();

  return {
    scene, colliders, pickups,
    onEnter() { parkExit(); },
    onLeave() { perf.hide?.(); },
    car, spawn: spawnAt,
    far: FOG.camFar,
    outdoors: true,
    groundAt: terrain.groundAt,
    waterZones: waterZones(),
    surfaceAt: (x, z) => (waterDepthAt(x, z) > 0.04 ? 'water' : 'gravel'),
    toneMapping: THREE.ACESFilmicToneMapping, exposure: TORCH_TONE.exposure,
    extraction: true,
    // ?debug / tests
    layout, zones, perf, shells, treeCount: ground.trees.count,
    // For good (nothing calls it yet; depot2 never frees anything either). Materials are shared, so geometry only.
    dispose() { ground.dispose(); shells.dispose(); },
    update(dt) {
      sky.update(dt);
      const px = camera.position.x, pz = camera.position.z;
      for (const z of zones) z.update?.(px, pz);
      shells.update(px, pz);
      if (!moonOn) { moonOn = true; moon.castShadow = true; }
      if (Math.hypot(px - moonAt.x, pz - moonAt.z) > PERF.moonRecentre) {
        moonAt.set(px, 0, pz);
        moon.target.position.copy(moonAt);
        moon.position.set(px - 24, 42, pz + 18);
        moon.shadow.needsUpdate = true;
      }
      perf.update(dt);
    },
  };
}
