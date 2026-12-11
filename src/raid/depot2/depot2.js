// The new depot, stage 1a (#311): the skeleton. Terrain, tracks and turnouts, roads, fences, the ditch and culvert,
// grey building volumes, a few existing models, zones that switch off by distance, instanced repeats, fake lamps,
// a moon shadow that follows you and a debug counter. Loot and the office alarm (3a), the guards and the rest (3b: guards.js).
import * as THREE from 'three';
import { TORCH_TONE } from '../../data/flashlight.js';
import { attachSky } from '../../world/sky.js';
import { parkVehicle } from '../exits.js';
import { DEBUG } from '../../debug.js';
import { buildTrackLayout, distanceToTracks } from './trackLayout.js';
import { createZone } from './kit.js';
import { createTerrain, waterZones } from './terrain.js';
import { createTracks } from './tracks.js';
import { placeWagons } from './rollingStock.js';
import { createStation } from './station.js';
import { createWorks } from './works.js';
import { createWarehouseYard } from './warehouseYard.js';
import { createGraveyard } from './graveyard.js';
import { createTrees } from './trees.js';
import { createPerf } from './perf.js';
import { createOfficeBlock } from './officeBlock.js';
import { createDepot2Loot } from './loot.js';
import { createDepot2Guards } from './guards.js';
import { createScrapHeaps } from '../scrapHeaps.js';
import { waterDepthAt } from '../water.js';
import { MAP, FOG, PERF, PLACES as P, STANDING, TRACKS as T, CLEAR } from '../../data/depot2.js';

// Where your vehicle stands: the bike at the station, the car and the UAZ in the bushes up north.
// Rotations: the models point along +x.
const EXITS = {
  bicycle: { x: P.bicycle.x, z: P.bicycle.z, rot: Math.PI / 2 + 0.4, toward: { x: -13, z: -9 } },
  lada: { x: P.carSpot.x, z: P.carSpot.z, rot: Math.PI / 2 + 0.9, toward: { x: 0, z: 128 } },
  uaz: { x: P.carSpot.x, z: P.carSpot.z, rot: Math.PI / 2 + 0.9, toward: { x: 0, z: 128 } },
};

// Buildings must stand 3.1 m from every track centre (the docs' clearance); logged in ?debug so a nudge is easy to spot.
function checkClearance(layout) {
  const rects = {
    station: P.station, wing: P.wing, signalBox: P.signalBox, office: { x0: P.office.x - P.office.w / 2, x1: P.office.x + P.office.w / 2, z0: P.office.z - P.office.d / 2, z1: P.office.z + P.office.d / 2 },
    hallSaw: P.hall.saw, hallAnnex: P.hall.annex, boiler: { x0: P.boiler.x - P.boiler.w / 2, x1: P.boiler.x + P.boiler.w / 2, z0: P.boiler.z - P.boiler.d / 2, z1: P.boiler.z + P.boiler.d / 2 },
    garages: P.garages, shelter: { x0: P.shelter.x - 5, x1: P.shelter.x + 5, z0: P.shelter.z - 6, z1: P.shelter.z + 6 },
    substation: { x0: P.substation.x - 1.5, x1: P.substation.x + 1.5, z0: P.substation.z - 1.5, z1: P.substation.z + 1.5 },
    oilShed: { x0: P.oilShed.x - 1.5, x1: P.oilShed.x + 1.5, z0: P.oilShed.z - 2, z1: P.oilShed.z + 2 },
    hutBox: { x0: P.guardHut.x - 2, x1: P.guardHut.x + 2, z0: P.guardHut.z - 2, z1: P.guardHut.z + 2 },
    tower: { x0: P.waterTower.x - 2, x1: P.waterTower.x + 2, z0: P.waterTower.z - 2, z1: P.waterTower.z + 2 },
    warehouse: { x0: P.warehouse.x0, x1: P.warehouse.x1, z0: P.warehouse.z0, z1: P.warehouse.z1 },
    hallWest: { x0: P.hall.nave.x0, x1: P.hall.nave.x0, z0: P.hall.nave.z0 + 3, z1: P.hall.nave.z1 - 4 }, // the long walls; the gates and the back wall sit on the tracks by design
    hallEast: { x0: P.hall.nave.x1, x1: P.hall.nave.x1, z0: P.hall.nave.z0 + 3, z1: P.hall.nave.z1 - 4 },
  };
  const bad = [];
  for (const [name, b] of Object.entries(rects)) {
    let min = Infinity;
    for (let x = b.x0; x <= b.x1; x += 1) for (const z of [b.z0, b.z1]) min = Math.min(min, distanceToTracks(layout, x, z));
    for (let z = b.z0; z <= b.z1; z += 1) for (const x of [b.x0, b.x1]) min = Math.min(min, distanceToTracks(layout, x, z));
    if (min < CLEAR.trackToWall - 0.05) bad.push([name, +min.toFixed(2)]);
  }
  if (bad.length) console.warn('depot2: closer to a track than', CLEAR.trackToWall, 'm:', JSON.stringify(bad));
  return bad;
}

// camera, player, isPlaying: shared with the rest of the game (see raidLocation.js).
export function createDepot2({ camera, player, isPlaying = () => true, failRaid = () => {}, carrying = () => false }) {
  const scene = new THREE.Scene();
  scene.background = new THREE.Color(FOG.sky);
  scene.fog = new THREE.Fog(FOG.color, FOG.near, FOG.far);
  scene.userData.acoustics = { default: 'concrete', ground: 'gravel', outdoor: true };
  const colliders = [];

  scene.add(new THREE.AmbientLight(0x6b7a6b, 0.5));
  // The moon: the only shadowed light besides your flashlight. Its shadow square (60 x 60 m) follows you.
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

  const layout = buildTrackLayout();
  const terrain = createTerrain({ scene, colliders });
  const tracks = createTracks({ scene, layout, colliders });

  // The goods train on the loop (4 wagons) in its own little zone.
  const train = createZone('train', { x0: -15, x1: 35, z0: -2, z1: 12 }, colliders);
  scene.add(train.group);
  placeWagons(train, STANDING.goodsTrain.centresX.map((x) => ({ kind: 'box', x, z: T.loopZ })));

  const station = createStation({ scene, colliders });
  const zones = [
    train, station.zone, createWorks({ scene, colliders, layout }).zone,
    createWarehouseYard({ scene, colliders }).zone, createGraveyard({ scene, colliders }).zone,
  ];
  const trees = createTrees({ scene, colliders, layout });
  const clearance = DEBUG ? checkClearance(layout) : [];

  // Invisible walls round the map edge so you can't walk off into the fog.
  for (const [x0, x1, z0, z1] of [[MAP.minX, MAP.maxX, MAP.minZ - 1, MAP.minZ], [MAP.minX, MAP.maxX, MAP.maxZ, MAP.maxZ + 1],
    [MAP.minX - 1, MAP.minX, MAP.minZ, MAP.maxZ], [MAP.maxX, MAP.maxX + 1, MAP.minZ, MAP.maxZ]]) {
    colliders.push(new THREE.Box3(new THREE.Vector3(x0, 0, z0), new THREE.Vector3(x1, 3, z1)));
  }

  // Your vehicle (bike / Łada / UAZ), like the old depot: look at it and press E to drive home.
  const car = new THREE.Group();
  scene.add(car);
  const spawnAt = { position: new THREE.Vector3(), lookAt: new THREE.Vector3() };
  const parkExit = () => {
    parkVehicle({ car, spots: EXITS, spawn: spawnAt, colliders });
    car.traverse((o) => { if (o.isMesh) { o.castShadow = true; o.receiveShadow = true; } });
  };
  parkExit();

  // The works office (the real kantor with its alarm) and the substation that switches the alarm off (#314).
  let activeAt = 0;   // when I was last here (update runs only then)
  const here = () => performance.now() - activeAt < 250;
  const officeBlock = createOfficeBlock({ scene, colliders, camera, player, isPlaying, here });

  // Cables to pick up, rolled again on every enter, and the traction motor on its bench (#314, src/data/depot2Loot.js).
  const pickups = new Set();
  const loot = createDepot2Loot({ scene, colliders, pickups, groundAt: terrain.groundAt, officeSpots: officeBlock.office.lootSpots });

  // Steel scrap heaps (#338): a few are full each raid (src/raid/scrapHeaps.js); their boxes join the colliders before the guards sort them.
  const scrapHeaps = createScrapHeaps({ scene, groundAt: terrain.groundAt });
  colliders.push(...scrapHeaps.colliders);

  // The guards, the signalman, the yard dog and the railway worker (3b): built last, they sort the finished colliders into what they walk round.
  const guards = createDepot2Guards({ scene, camera, player, isPlaying, here, failRaid, carrying, colliders, extraSight: trees.sightBoxes, groundAt: terrain.groundAt, officeBlock, station, alarm: officeBlock.alarm, car, spawn: spawnAt });

  const sky = attachSky(scene, { camera, outdoor: true, moon, stealth: true });
  const perf = createPerf(scene);

  const place = {
    scene, colliders,
    pickups,
    scrapHeaps,
    onEnter() {
      parkExit();
      officeBlock.reset();   // armed again, new wire
      loot.reroll(camera.position.x, camera.position.z);
      scrapHeaps.reroll();
      guards.onEnter();     // everybody back to their posts, a new hut roll
    },
    onLeave() { perf.hide?.(); officeBlock.stop(); guards.onLeave(); },
    // The office alarm for the guards (3b): place.alarm.onRing(fn), .onRelease(fn), .ringing, .cordon, .entrance (see alarm.js).
    alarm: officeBlock.alarm,
    car,
    spawn: spawnAt,
    far: FOG.camFar,
    outdoors: true,
    groundAt: terrain.groundAt,
    waterZones: waterZones(),
    surfaceAt: (x, z) => (waterDepthAt(x, z) > 0.04 ? 'water' : 'gravel'),
    toneMapping: THREE.ACESFilmicToneMapping, exposure: TORCH_TONE.exposure,
    extraction: true,
    // ?debug / tests
    layout, zones, clearance, perf, treeCount: trees.count, guards, posts: guards.posts,
    update(dt) {
      activeAt = performance.now();
      sky.update(dt);
      const px = camera.position.x, pz = camera.position.z;
      officeBlock.update(dt, px, pz);
      loot.update(dt, px, pz);
      guards.update(dt);
      for (const z of zones) z.update(px, pz);
      // moon shadow: switch on after the first frame (so the flashlight's light is in the scene first), then follow you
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
  return place;
}
