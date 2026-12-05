// Turns a generator "type" (src/data/generator.js) into a raid location whose
// building is built NEW every time you enter it (raidLocation.js calls onEnter).
// The scene, the colliders list, the pickups set, the spawn and the car anchor
// are made once and kept; only their contents are swapped, so the shared raid
// systems (pickups, car use, exit marker) keep working.
//   ?debug&seed=123 builds the same building every time; the seed is shown
//   in the corner under ?debug.
import { TORCH_TONE } from '../../data/flashlight.js';
import * as THREE from 'three';
import { GENERATOR } from '../../data/generator.js';
import { DEBUG } from '../../debug.js';
import { createCar } from '../car.js';
import { createRng } from './rng.js';
import { attachSky } from '../../world/sky.js'; // sky, weather, moon (#206)
import { buildBuilding } from './assemble.js';
import { createLive } from '../hazards/live.js';
import { createHazards } from '../hazards/index.js';
import { createGates } from '../gates.js';
import { createVaults } from '../vaults.js';
import { createDoors } from '../doors.js';
import { createHiding } from '../hiding.js';
import { roomSeedFor, setPlaceSeed, registerGeneratedPlace } from '../../net/net.js';

// In a multiplayer room the host rolls every building for the whole lobby (net.js).
function pickSeed(placeId) {
  const forced = DEBUG ? new URLSearchParams(location.search).get('seed') : null;
  const n = forced === null ? NaN : Number(forced);
  if (Number.isFinite(n)) return n >>> 0;
  return roomSeedFor(placeId) ?? Math.floor(Math.random() * 4294967296);
}

function disposeTree(root) {
  root.traverse((o) => {
    o.geometry?.dispose();
    for (const m of [].concat(o.material ?? [])) m.dispose();
  });
}

// What each building is made of, for the sound engine (#184): default = untagged meshes,
// ground = the yard, outdoor = mostly open sky. Big props and floors are tagged where they are built.
const ACOUSTICS = {
  kolkhoz: { default: 'brick', ground: 'soil', outdoor: false },        // brick barn, packed-earth floor
  panelBlock: { default: 'plaster', ground: 'concrete', outdoor: false }, // flats: plaster, wood floors, fabric
  phoneExchange: { default: 'concrete', ground: 'concrete', outdoor: false }, // concrete halls, steel cable trays
  radarBase: { default: 'concrete', ground: 'gravel', outdoor: true },  // bunker in an open fenced field
};

export function makeGeneratedLocation({ id, name, tier, blurb, type, soundsLike }) {
  registerGeneratedPlace(id); // so a multiplayer host rolls a building for it too
  return {
    id, name, tier, blurb,
    create(ctx) {
      const typeCfg = GENERATOR.types[type];
      const scene = new THREE.Scene();
      const fogColor = typeCfg.fogColor ?? 0x2b2d27;
      scene.background = new THREE.Color(typeCfg.sky ?? fogColor); // a lighter sky than the fog: far trees and roofs show as silhouettes
      scene.fog = new THREE.Fog(fogColor, ...(typeCfg.fog ?? [7, 26]));
      scene.userData.acoustics = ACOUSTICS[type] ?? { default: 'concrete', ground: 'soil', outdoor: false }; // acoustics (#184)
      scene.add(new THREE.HemisphereLight(0x8a9174, 0x2b2d27, typeCfg.ambient ?? 0.35)); // very dim: the flashlight does the work

      // The sky from the world clock (#206): open yards get rain and daylight, indoor buildings keep most of their own fog and light.
      const open = !!ACOUSTICS[type]?.outdoor;
      const sky = ctx ? attachSky(scene, { camera: ctx.camera, outdoor: open, sight: open, stealth: true, fill: open, fogDay: open ? 1 : 0.35 }) : null;

      // Kept for the whole session; refilled on every enter.
      const colliders = [];
      const pickups = new Set();
      const spawn = { position: new THREE.Vector3(), lookAt: new THREE.Vector3() };
      const car = new THREE.Group();
      scene.add(car);
      const live = ctx ? createLive({ scene, camera: ctx.camera, isPlaying: ctx.isPlaying }) : null;
      const hazards = ctx ? createHazards({ scene, camera: ctx.camera, failRaid: ctx.failRaid, isPlaying: ctx.isPlaying, colliders }) : null;
      const gates = ctx ? createGates({ scene, camera: ctx.camera, colliders, isPlaying: ctx.isPlaying }) : null;
      const doors = ctx?.player ? createDoors({ camera: ctx.camera, player: ctx.player, isPlaying: ctx.isPlaying }) : null; // F: open / shut (#151)
      const hiding = ctx?.player ? createHiding({ camera: ctx.camera, player: ctx.player, isPlaying: ctx.isPlaying }) : null; // wardrobes, lockers (#152)
      const vaults = ctx?.player ? createVaults({ camera: ctx.camera, player: ctx.player, isPlaying: ctx.isPlaying }) : null; // windows, low fences
      let content = null;
      let lamps = [];
      let floorAt = null; // (x, z) -> floor id of the building you're in
      let time = 0;

      let seedLabel = null;
      if (DEBUG) {
        seedLabel = document.createElement('div');
        seedLabel.style.cssText = 'position:fixed;right:8px;bottom:6px;font:11px monospace;color:#8f8d84;' +
          'opacity:.7;pointer-events:none;display:none;';
        document.body.appendChild(seedLabel);
      }

      function clear() {
        if (content) { scene.remove(content); disposeTree(content); content = null; }
        for (const child of [...car.children]) { car.remove(child); disposeTree(child); }
        colliders.length = 0;
        pickups.clear();
        lamps = [];
        live?.stop();
        hazards?.stop();
        gates?.stop();
        vaults?.setItems([]);
        doors?.setItems([]);
        hiding?.reset();
        hiding?.setItems([]);
      }

      // The ground floor, and any floors above it (#149): the same rooms one storey up,
      // with their own furniture and loot, merged into one building.
      function buildFloors(seed) {
        const ground = buildBuilding(createRng(seed), typeCfg);
        for (let level = 1; level < (typeCfg.floors ?? 1); level++) {
          const up = buildBuilding(createRng((seed + 7919 * level) >>> 0), typeCfg,
            { level, layout: ground.layout, stairs: ground.stairs, tubeMat: ground.tubeMat });
          const y = ground.storey * level;
          up.group.position.y = y;
          ground.group.add(up.group);
          for (const b of up.colliders) b.translate(new THREE.Vector3(0, y, 0));
          for (const v of up.vaults) v.box = v.box.clone().translate(new THREE.Vector3(0, y, 0));
          for (const d of up.doors) d.closed.translate(new THREE.Vector3(0, y, 0)); // its collider is in up.colliders, already moved
          ground.doors.push(...up.doors);
          for (const h of up.hides) { h.inside.y += y; h.out.y += y; }
          ground.hides.push(...up.hides);
          ground.colliders.push(...up.colliders);
          for (const p of up.pickups) ground.pickups.add(p);
          ground.lamps.push(...up.lamps);
          ground.vaults.push(...up.vaults);
          ground.gates.push(...up.gates);
          ground.hazards.residentDoors.push(...up.hazards.residentDoors);
        }
        return ground;
      }

      function onEnter() {
        clear();
        const forced = pickSeed(id);
        // If a seed ever gives a broken layout, try the next one.
        let built = null, seed = forced;
        for (let i = 0; i < 20 && !built; i++, seed = (seed + 1) >>> 0) {
          try { built = buildFloors(seed); } catch (e) { if (!/no room for the stairs/.test(e.message)) console.warn(e); }
        }
        if (!built) throw new Error('generator: could not build a building');
        seed = (seed - 1) >>> 0;
        setPlaceSeed(id, seed); // friends in the room see which building you're in
        content = built.group;
        scene.add(content);
        colliders.push(...built.colliders);
        for (const p of built.pickups) pickups.add(p);
        lamps = built.lamps;
        floorAt = built.surfaceAt;
        doors?.setItems(built.doors);
        hiding?.setItems(built.hides);
        live?.start(built, pickups);
        hazards?.start(built, typeCfg);
        gates?.start(built.gates);
        vaults?.setItems(built.vaults);

        const { yard } = built;
        car.add(createCar());
        car.position.set(yard.car.x, 0, yard.car.z);
        car.rotation.y = yard.car.rot;
        car.updateMatrixWorld(true);
        colliders.push(new THREE.Box3().setFromObject(car));
        spawn.position.set(yard.spawn.x, 0, yard.spawn.z);
        spawn.lookAt.set(yard.spawn.lookX, 1.7, yard.spawn.lookZ);

        if (seedLabel) { seedLabel.textContent = `seed ${seed}`; seedLabel.style.display = 'block'; }
      }

      return {
        scene, colliders, pickups, car, spawn,
        ceiling: typeCfg.scale?.wallHeight ?? GENERATOR.wallHeight, // a jump stops at the ceiling (playerControls.js)
        storey: (typeCfg.floors ?? 1) > 1 ? (typeCfg.scale?.wallHeight ?? GENERATOR.wallHeight) + 0.2 : 0, // ...of whichever floor you're on
        extraction: true,
        soundsLike, // boiler-house ambience
        surfaceAt: (x, z) => floorAt?.(x, z) ?? 'concrete', // footsteps by floor (raidLocation.js -> stealth.js)
        toneMapping: THREE.ACESFilmicToneMapping, exposure: TORCH_TONE.exposure, // soft highlights (#273)
        onEnter,
        onLeave() {
          clear();
          if (seedLabel) seedLabel.style.display = 'none';
        },
        // A faint flicker on the lamps now and then.
        update(dt) {
          time += dt;
          sky?.update(dt);
          live?.update(dt);
          hazards?.update(dt);
          gates?.update();
          vaults?.update();
          doors?.update(dt);
          hiding?.update();
          for (const l of lamps) {
            const dip = Math.sin(time * 37 + l.phase) * Math.sin(time * 5.3 + l.phase * 2) > 0.9;
            l.light.intensity = l.base ? l.base * (dip ? 0.4 : 1) : 0;
          }
        },
      };
    },
  };
}
