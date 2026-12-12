// The base: an old cellar under a communist-era block of flats.
// Puts together the room, fireplace, barrel stove, stripping bench, props, the sunny yard outside the
// windows, and sunbeams with floating dust. You walk around it with the
// same controls as in a raid, and leave by using the door (F: up to the courtyard; raids start from the map).
import * as THREE from 'three';
import { attachSky } from '../world/sky.js';
import { createRoom, createDoor, createOutside, ROOM, WINDOWS } from './room.js';
import { createFireplace } from './fireplace.js';
import { createBarrelStove } from './barrelStove.js';
import { createStoveStation } from './stoveStation.js';
import { createStrippingBench } from './strippingBench.js';
import { createStripStation } from './stripStation.js';
import { createElectronicsBench } from './electronicsBench.js'; // electronics workbench (#34)
import { createSmeltStation } from './smeltStation.js'; // smelting furnace crucible (#90)
import { createCraftBench } from './craftBench.js'; // steel workbench: make gear from steel (#342)
import { createScrapStation } from './scrapStation.js'; // torch and anvil: scrap -> steel (#341)
import { createChemLab } from './chemLab.js'; // chemical lab (#35)
import { createGenerator } from './generator.js'; // generator (#90)
import { createStorageHud } from './storageHud.js';
import { createHeatMeter } from './heat.js';
import { raidDue } from './police.js';
import { createPoliceRaid } from './policeRaid.js'; // militia raid when Heat is too high (#29)
import { createProps } from './props.js';
import { createUpgradeShop } from './upgradeShop.js';
import { createBicycle } from './garageVisuals.js';
import { createMapBoard, createLocationMap } from './locationMap.js';
import { applyUpgradeVisuals, createUpgradeBoard } from './upgradeVisuals.js';
import { dropSmallShadows } from './shadowBudget.js';
import { glowTexture } from './textures.js';
import { createCellarAudio } from './cellarAudio.js';
import { createStash, stashCollider } from './stash.js'; // wardrobe: overview of what's stored (#214)
import { createBed, bedCollider } from './bed.js'; // mattress: sleep, the world clock jumps (#201)
import { createPhone, phoneCollider } from './phone.js'; // landline: call the scrapyard, pawnshop, garage (#193)
import { makePoster, makeCalendar, setCalendarDate, hang } from '../ui/decor/place.js'; // poster and calendar on the wall (#38)
import { state } from '../state.js';
import { onTimeJump } from '../world/clock.js';
import { dateOf } from '../world/calendar.js';
import { createInteraction } from '../interact.js';
import { createRadio } from '../market/radio.js'; // the news radio (#25) lives in the market folder

// Direction the sunlight travels (from the yard, down through the windows).
const SUN_DIR = new THREE.Vector3(-1.2, -2.0, 3).normalize();

// camera: the player's eyes (shared with the raid). onDoor: called when leaving.
// isPlaying: false while the pause screen is up (so E does nothing then).
export function createCellarView(camera, { onDoor, isPlaying = () => true, locations = [], goTo = () => {}, calls = {} }) {
  const scene = new THREE.Scene();
  const fog = 0x16130f; // dark, warm, a bit smoky
  scene.background = new THREE.Color(fog);
  scene.fog = new THREE.Fog(fog, 6, 18);
  scene.userData.acoustics = { default: 'concrete', ground: 'concrete', outdoor: false }; // concrete basement room (#184)

  const room = createRoom(), props = createProps();
  const outside = createOutside();
  scene.add(room, props, outside);
  const door = createDoor();
  scene.add(door);
  const fireplace = createFireplace();
  scene.add(fireplace.object);
  // Barrel stove against the left wall, hatch facing into the room (cable burning, #10).
  const stove = createBarrelStove({
    position: new THREE.Vector3(-ROOM.w / 2 + 0.8, 0, 1.6),
    facing: 0,
    pipeToWallAt: 0.8,
  });
  stove.object.userData.acoustic = 'metal'; // acoustics (#184)
  scene.add(stove.object);
  const stoveUse = createStoveStation(camera, stove, isPlaying);
  // Stripping bench along the right wall: the slow way to bright copper (#17).
  const bench = createStrippingBench({ position: new THREE.Vector3(ROOM.w / 2 - 0.35, 0, -1.4), facing: Math.PI / 2 });
  scene.add(bench.object);
  const generator = createGenerator(scene, camera, isPlaying, room.userData.solids); // back-right corner, once bought
  const audio = createCellarAudio(scene, { fireplace, stove, bench, generator }); // all cellar sounds (#84)
  const benchUse = createStripStation(camera, bench, isPlaying, audio.sfx.benchStart);
  const electronics = createElectronicsBench(scene, camera, isPlaying, room.userData.solids);
  const lab = createChemLab(scene, camera, isPlaying, room.userData.solids); // front wall, right corner
  const smelter = createSmeltStation(scene, camera, stove, isPlaying);
  const scrapper = createScrapStation(scene, camera, isPlaying);
  const storage = createStorageHud();
  // Catalogue board on the right wall opens the upgrade shop (#19); upgrades change how the stations look.
  const board = createUpgradeBoard();
  scene.add(board);
  let sunlight = null; // set below; upgradeLook runs once before it exists
  const upgradeLook = () => { applyUpgradeVisuals({ stove, bench, electronics, lab }); smelter.refresh(); scrapper.refresh(); dropSmallShadows(scene); if (sunlight) sunlight.sun.shadow.needsUpdate = true; };
  upgradeLook();
  const shopUse = createUpgradeShop(camera, board, isPlaying, upgradeLook, audio.sfx);
  // Map on the front wall (#23): E opens it, pick a raid there.
  const mapBoard = createMapBoard();
  scene.add(mapBoard);
  const mapUse = createLocationMap(camera, mapBoard, { locations, goTo, isPlaying, sfx: audio.sfx });
  hang(scene, makePoster(2, 0.62), 3.2, 1.5, -ROOM.d / 2 + 0.01, 'n', -0.03); // "Tomorrow will be bright", back wall
  // Tear-off calendar between the windows: shows today's date, redrawn when the day changes (#214).
  const calendar = makeCalendar(0.3, dateOf(state.day));
  hang(scene, calendar, 0, 1.55, -ROOM.d / 2 + 0.01, 'n');
  let calendarDay = state.day;
  const syncCalendar = () => {
    if (state.day === calendarDay) return;
    calendarDay = state.day;
    setCalendarDate(calendar, dateOf(state.day));
  };
  onTimeJump(syncCalendar);
  scene.add(createBicycle()); // your first vehicle leans in the front-left corner (#24)
  const phone = createPhone(scene, camera, isPlaying, calls); // wall shelf on the back wall
  const radio = createRadio(scene, camera, isPlaying); // table + radio at the back wall, E to listen
  const heatMeter = createHeatMeter();
  const police = createPoliceRaid(scene, camera, door);
  const stash = createStash(scene, camera, isPlaying); // wardrobe on the right wall
  const bed = createBed(scene, camera, isPlaying, () => !police.running && !raidDue()); // back-left corner

  // What the player bumps into: walls, the closed door, the hearth and furniture.
  scene.updateMatrixWorld(true);
  const solids = [...room.userData.solids, ...door.userData.solids, ...fireplace.object.userData.solids, ...stove.object.userData.solids, ...bench.object.userData.solids];
  const colliders = [...solids.map((obj) => new THREE.Box3().setFromObject(obj)), ...props.userData.colliders, bedCollider(), stashCollider(), phoneCollider()];
  const craftBench = createCraftBench(scene, camera, isPlaying, colliders, audio.sfx);
  dropSmallShadows(scene); // tiny parts don't need to cast shadows (#362); after the last station is built

  sunlight = addSunlight(scene);
  const dust = addSunbeams(scene);

  // Faint cold fill so corners far from the fire aren't pitch black.
  scene.add(new THREE.HemisphereLight(0x8494a6, 0x2a2018, 0.45));

  // The sky outside the windows follows the world clock: the sun and its beams fade at night, a moon comes in instead (#206).
  const sky = attachSky(scene, { camera, fog: false, fill: false, sun: sunlight.sun, spill: sunlight.spills, dayFade: dust.fade, dim: outside });

  // Use the door (F) and you go up to the courtyard, like the courtyard's door back down.
  // (Open panels swallow the keys themselves, so F can't reach this while one is up.)
  const doorUse = createInteraction(camera, door, { text: 'Wyjdź na podwórko', maxDistance: 2.6, onUse: () => onDoor() });

  let sunTimer = 0;
  return {
    scene, colliders,
    ceiling: ROOM.h, // a jump stops here (src/raid/playerControls.js)
    // You come in through the door, looking at the fire (a step away, so you don't walk straight back out).
    spawn: { position: new THREE.Vector3(2.4, 0, 2.4), lookAt: new THREE.Vector3(0, 1.0, -0.8) },
    far: 400, // the sky outside the windows is far away
    toneMapping: THREE.ACESFilmicToneMapping,
    exposure: 1.45,
    update(dt) {
      // The sun never moves, so its shadow map is redrawn only twice a second (every frame during the raid, when things move in it).
      sunTimer -= dt;
      if (sunTimer <= 0 || police.running) { sunlight.sun.shadow.needsUpdate = true; sunTimer = 0.5; }
      sky.update(dt);
      fireplace.update(dt);
      audio.update(dt);
      if (police.update(dt)) { stove.update(dt); storage.update(); heatMeter.update(); return; } // the militia is here: everything else waits
      stove.update(dt);
      stoveUse.update(dt);
      benchUse.update(dt); electronics.update(); smelter.update(dt); scrapper.update(dt); craftBench.update(); generator.update(); lab.update();
      shopUse.update();
      mapUse.update();
      phone.update();
      bed.update();
      stash.update();
      syncCalendar();
      radio.update(dt);
      storage.show(true);
      heatMeter.show(true);
      heatMeter.update();
      storage.update();
      dust.update(dt);
      if (isPlaying()) doorUse.update();
      else doorUse.reset();
    },
    onLeave: () => {
      doorUse.reset();
      stoveUse.reset();
      benchUse.reset(); electronics.reset(); smelter.reset(); scrapper.reset(); craftBench.reset(); generator.reset(); lab.reset();
      shopUse.reset();
      mapUse.reset();
      phone.reset();
      bed.reset();
      stash.reset();
      radio.reset();
      police.reset();
      storage.show(false);
      heatMeter.show(false);
    },
  };
}

// Sunlight from outside. The walls block it, so it only gets in through
// the windows and paints two bright patches (with bar shadows) on the floor.
function addSunlight(scene) {
  const sun = new THREE.DirectionalLight(0xfff1d6, 4.5);
  sun.target.position.set(0, 0, -2);
  sun.position.copy(sun.target.position).addScaledVector(SUN_DIR, -14);
  sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048);
  sun.shadow.autoUpdate = false; // redrawn from the cellar's update() instead (#362)
  sun.shadow.needsUpdate = true;
  const cam = sun.shadow.camera;
  cam.left = cam.bottom = -9; cam.right = cam.top = 9;
  cam.near = 1; cam.far = 40;
  sun.shadow.bias = -0.0005;
  sun.shadow.normalBias = 0.02;
  scene.add(sun, sun.target);

  // Soft daylight spilling in under each window.
  const spills = [];
  for (const win of WINDOWS) {
    const spill = new THREE.PointLight(0xc8d6e8, 1.6, 6, 2);
    spill.position.set(win.x, (win.bottom + win.top) / 2 - 0.1, -ROOM.d / 2 + 0.35);
    scene.add(spill);
    spills.push(spill);
  }
  return { sun, spills };
}

// Faint beams of light from each window to the floor, with dust floating in them.
function addSunbeams(scene) {
  const beamMat = new THREE.MeshBasicMaterial({
    vertexColors: true, transparent: true, opacity: 0.12, blending: THREE.AdditiveBlending,
    depthWrite: false, side: THREE.DoubleSide,
  });
  const beams = [];
  for (const win of WINDOWS) {
    const z = -ROOM.d / 2;
    const corners = [
      [win.x - win.width / 2, win.bottom], [win.x + win.width / 2, win.bottom],
      [win.x + win.width / 2, win.top], [win.x - win.width / 2, win.top],
    ].map(([x, y]) => new THREE.Vector3(x, y, z));
    // Follow the sun direction from each window corner down to the floor
    const floorCorners = corners.map((c) => c.clone().addScaledVector(SUN_DIR, c.y / -SUN_DIR.y));
    const pos = [], col = [];
    const bright = [1, 0.95, 0.85], dim = [0.15, 0.14, 0.12];
    for (let i = 0; i < 4; i++) {
      const a = corners[i], b = corners[(i + 1) % 4], c = floorCorners[(i + 1) % 4], d = floorCorners[i];
      for (const [p, k] of [[a, bright], [b, bright], [c, dim], [a, bright], [c, dim], [d, dim]]) {
        pos.push(p.x, p.y, p.z); col.push(...k);
      }
    }
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
    geo.setAttribute('color', new THREE.Float32BufferAttribute(col, 3));
    scene.add(new THREE.Mesh(geo, beamMat));
    beams.push({ corners, floorCorners });
  }

  // Dust specks that drift slowly inside the beams.
  const perBeam = 140;
  const count = perBeam * beams.length;
  const seeds = [];
  const positions = new Float32Array(count * 3);
  for (let i = 0; i < count; i++) seeds.push({ s: Math.random(), u: Math.random(), v: Math.random(), speed: 0.01 + Math.random() * 0.03, phase: Math.random() * 6 });
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(positions, 3));
  const points = new THREE.Points(geo, new THREE.PointsMaterial({
    map: glowTexture(1), color: 0xfff2d8, size: 0.012, transparent: true, opacity: 0.8,
    blending: THREE.AdditiveBlending, depthWrite: false,
  }));
  scene.add(points);

  const p = new THREE.Vector3(), top = new THREE.Vector3(), bottom = new THREE.Vector3();
  let time = 0;
  function update(dt) {
    time += dt;
    for (let i = 0; i < count; i++) {
      const sd = seeds[i];
      const { corners: c, floorCorners: f } = beams[Math.floor(i / perBeam)];
      sd.s = (sd.s + sd.speed * dt) % 1; // slowly sink along the beam
      const u = sd.u + Math.sin(time * 0.3 + sd.phase) * 0.05, v = sd.v + Math.cos(time * 0.2 + sd.phase) * 0.05;
      // Point inside the window rectangle, then slide it along the beam
      top.copy(c[0]).lerp(c[1], u).lerp(c[3].clone().lerp(c[2], u), v);
      bottom.copy(f[0]).lerp(f[1], u).lerp(f[3].clone().lerp(f[2], u), v);
      p.copy(top).lerp(bottom, 0.05 + sd.s * 0.9);
      positions.set([p.x, p.y, p.z], i * 3);
    }
    geo.attributes.position.needsUpdate = true;
  }
  return { update, fade: [beamMat, points.material] };
}
