// The railway depot: a second raid location, by Noze-w-zupie (#55, #57),
// fitted into the game as a "place" like the cellar and the boiler house.
// Night, rails and sleepers, crates to hide behind, and two OKT guards with
// dogs. You walk with the same controls as everywhere else, carry loot in
// the same bag, pay bribes from the same money, and drive home in your car.
//
// The guards (src/raid/guardAI.js) hear you when you move, see you in their
// flashlight beam, and their dogs smell you. Once one sees you he calls you
// over: walk up and pay (E) within 30 s, or he lets the dog go and it bites.
// Stand in front of him and refuse to pay, and he uses the baton (paying
// then costs more). Q throws a sausage to pull a dog away.
import { TORCH_TONE } from '../data/flashlight.js';
import * as THREE from 'three';
import { attachSky } from '../world/sky.js'; // sky, weather and moon phase (#206)
import { GuardPost, HOSTILE_STATES } from './guardAI.js';
import { createSpotLoot } from './spotLoot.js';
import { LOOT as LOOT_TABLE_ALL } from '../data/loot.js';
import { createDepotHud } from './depotHud.js';
import { createCuffScene } from './cuffScene.js';
import { createGuardSounds } from './sounds/guardSounds.js';
import { createSpeechBubble, createAwarenessMark } from './guardBubble.js';
import { createRailWorker } from './workerAI.js';   // the railway worker who tells the guards about thefts
import { currentNoise, currentVisibility, currentBodyPoints, currentHidden } from './stealth.js';
import { SPOT } from '../data/stealth.js';
import { setWatchers, setAlarmNoise } from './stealthBars.js';
import { canHearLine } from './guardBubble.js';
import { CONTROLS } from '../data/controls.js';
import { state, saveGame } from '../state.js';
import { parkVehicle } from './exits.js';
import { addWagons, WAGONS } from './depotWagons.js';
import { createLadders } from './ladders.js';
import { createHiding } from './hiding.js';
import { makeSignpost } from '../ui/decor/place.js'; // invented signs and posters (#38)
import { isOnline, myRole, myNetId, friendList, send, sendTo, onMessage } from '../net/net.js';
import { NET } from '../data/net.js';
import { createGuardHut } from './guardHut.js';
import { rollHutEvent, hutMood } from './hutEvents.js';
import { createHutSounds } from './sounds/hutSounds.js';
import { DEBUG } from '../debug.js';
import { buildNavGraph } from './navGraph.js';
import { buildGrid, box3Bounds } from './obstacleGrid.js';
import { createAiLevels } from './aiLevels.js';
import { createAiDebug } from './aiDebug.js';
import { AI_LEVELS } from '../data/aiLevels.js';
import { createOfficeNav } from './officeNav.js';
import { createShedNav } from './shedNav.js';
import { createHutNav } from './hutNav.js';
import { createNavGraphDebug } from './navGraphDebug.js';
import { createWarehouse } from './depotWarehouse.js';
import { createOffice } from './depotOffice.js';
import { OFFICE } from '../data/depotOffice.js';
import { createOfficeAlarm } from './officeAlarm.js';
import { SUBSTATION } from '../data/officeAlarm.js';
import { createSubstation } from './depotSubstation.js';
import { createPowerLine } from './depotPowerLine.js';
import { createCatenary, beamLength } from './depotCatenary.js';   // the overhead traction line (docs/TRACTION.md)
import { CATENARY } from '../data/catenary.js';
import { createDepotAlarm } from './depotAlarm.js';
import { createDoors } from './doors.js';
import { createDoorSync } from './doorSync.js';
import { createShunter, createBoxWagon, createSiding, createCoupling, BUFFER_REACH } from './depotTrain.js';
import { createTruck } from './depotTruck.js';
import { sidingAlignment, createTurnout } from './depotTrack.js';
import { createConcreteFence } from './depotFence.js';
import { createSlabRoad } from './depotRoad.js';
import { placeJunk } from './depotJunk.js';
import { createLedge } from './depotLedge.js';
import { createGround, polyDist } from './depotGround.js';
import { createYardFloor } from './depotYardFloor.js';
import { createGroves } from './depotTrees.js';
import { createKennel } from './dogKennel.js';
import { storageAlignment, createBranchSwitch, branchSleepers } from './depotStorage.js';
import { createCoalHeap, createCoalWagon } from './depotCoal.js';
import { createWaterTower } from './depotWaterTower.js';
import { createWornPaths } from './depotPaths.js';
import { createTerrain } from './depotTerrain.js';
import { createShuntingSignal } from './depotSignal.js';
import { createSodiumLamp } from './depotLamp.js';
import { mergeStatic } from './mergeStatic.js';
import { GUARD_TUNING, DUO_TUNING, GUARD_SPAWN } from '../data/guards.js';
import { createGuardSpawner } from './guardSpawn.js';
import { SHADOW_TUNING } from '../data/depot.js';
import { createDepotShadows } from './depotShadows.js';
import { waterDepthAt } from './water.js';

const MAP = { x0: -40, x1: 62, z0: -62 };      // the depot reaches from x -40 to 62 across, z -62 (south end of the yard)...
const NORTH = 100;                             // ...up to +100 m north along the tracks
// Three exit spots (#304), one per vehicle; only the one for state.vehicle is shown (exits.js). The car stands at the
// start of the slab road, clear of the siding's long curve; the bike leans at a footpath gap in the weeds beside the
// road, the van has the wide verge on the other side. Rotations: the models point along +x, the road runs along z.
const TOWARD_GATE = { x: 27.5, z: 8 };    // you look (and walk) down the road to the yard gate
const EXITS = {
  bicycle: { x: 37.4, z: 27.2, rot: Math.PI / 2 + 0.5, toward: TOWARD_GATE },
  lada: { x: 33.6, z: 31.8, rot: Math.PI / 2 + 0.22, toward: TOWARD_GATE },
  uaz: { x: 28.4, z: 34.2, rot: Math.PI / 2 + 0.1, toward: TOWARD_GATE },
};
const START = new THREE.Vector3(31.2, 0, 30.4);   // where you appear: parkVehicle() moves it next to your vehicle
// Possible spots for loot: railway cable is the reason to come here. Every raid a random handful of them get a
// piece (LOOT.depot in src/data/loot.js). Typed spots (src/raid/cableSpots.js): the kind says what the cable hangs on and
// which cables belong there; `snap` slides the rough x, z onto the nearest wall, wagon, lorry or pole face.
// turn: the way a floor cable (trench, rubble, loose) points.
const LOOT_TABLE = LOOT_TABLE_ALL.depot;
const LOOT = [
  { kind: 'trench', x: 2.2, z: 6, turn: Math.PI / 2 },           // in a furrow beside the main line
  { kind: 'loose', x: -7.8, y: 0, z: -4.6, turn: 0.6 },          // behind a crate
  { kind: 'trench', x: 6.2, z: -11.5, turn: Math.PI / 2 },
  { kind: 'loose', x: -10.5, y: 0, z: 12.4, turn: 0.3 },
  { kind: 'trench', x: 2.6, z: -24, turn: Math.PI / 2 },         // deep in, near the second guard
  { kind: 'facade', x: 20.2, y: 1.1, z: -33.2, snap: true },     // goods shed, down the wall above the track-side platform (a 1.1 m block)
  { kind: 'machine', x: 33.3, y: 1.1, z: -28.5, snap: true },    // the lorry's tail, seen from the loading dock (y: the dock top; the dock block itself is too low to snap to)
  { kind: 'machine', x: 0.3, z: 7.4, snap: true },               // the first main-line wagon, its side by the bogies
  { kind: 'machine', x: -0.3, z: -12.6, snap: true },            // the second main-line wagon
  { kind: 'machine', x: 2.4, z: -16.0, snap: true },             // the far wagon
  { kind: 'trench', x: 1.9, z: 33, turn: Math.PI / 2 },          // next to the track, far north (clear of the catenary pole at z 40.7)
  { kind: 'rubble', x: 16.2, z: -42.8, turn: 0.2 },              // at the foot of the coal heap
  { kind: 'rubble', x: 18.65, z: -45.8, turn: Math.PI / 2 },            // east side of the coal heap
  { kind: 'wall', x: 20.2, y: 1.1, z: -27.0, snap: true },       // goods shed, along the wall by the track-side platform
  { kind: 'facade', x: 24.0, z: -9.6, snap: true },              // by the shed's north gable, under the lamp
  { kind: 'wall', x: 47.8, z: 4.5, snap: true },                 // the office's outer wall, a run on brackets
  { kind: 'overhead', x: 3.1, z: 40.7, snap: true },             // the wire coming down a catenary pole (the poles stand 3.1 m east of the main line)
  { kind: 'overhead', x: 3.1, z: -4.3, snap: true },
  { kind: 'overhead', x: 3.1, z: -49.3, snap: true },
  { kind: 'loose', x: -7.1, y: 0, z: 21.5, turn: 0.8 },          // behind the far crate
  { kind: 'loose', x: -7.4, y: 0, z: 11.6, turn: 2.0 },          // beside the big crate
];
// Cables on the buildings' walls: a run on brackets, a groove in the plaster, a line down a facade. Separate from
// LOOT so every raid has 5-6 more (with the yard's own about 20-30 kg, LOOT_TABLE.walls), not one or two by luck. Rough x, z just
// inside (or outside) the wall; `snap` finds the face.
const WALL_LOOT = [
  // goods shed, inside (walls x 22..32, z -48..-12)
  { kind: 'wall', x: 22.7, z: -40, snap: true },
  { kind: 'wall', x: 22.7, z: -17, snap: true },
  { kind: 'inWall', x: 31.3, z: -40, snap: true },
  { kind: 'wall', x: 31.3, z: -19, snap: true },
  { kind: 'wall', x: 27.5, z: -12.7, snap: true },
  { kind: 'inWall', x: 26.5, z: -47.3, snap: true },
  // goods shed, outside
  { kind: 'wall', x: 32.5, z: -42, snap: true },
  { kind: 'facade', x: 29.5, z: -11.5, snap: true },
  // office (walls x 40.8..54.8, z -6.5..2.5), ground floor rooms
  { kind: 'inWall', x: 41.5, z: 0, snap: true },
  { kind: 'wall', x: 46.2, z: 1.8, snap: true },
  { kind: 'wall', x: 53, z: -5.8, snap: true },
  { kind: 'inWall', x: 54.1, z: 0.5, snap: true },
  // office, outside
  { kind: 'wall', x: 55.3, z: -3, snap: true },
  { kind: 'facade', x: 43.5, z: -7.0, snap: true },
  // the small brick box by the fence (x 51..54.2, z -16.8..-13.2)
  { kind: 'wall', x: 53.7, z: -15, snap: true },
  { kind: 'wall', x: 52.6, z: -17.3, snap: true },
];

// Multiplayer: the host's computer is the guards' only brain. It runs them for
// everyone in the depot (even while the host is somewhere else) and sends a
// picture of them about 12 times a second; friends only draw that picture and
// send their bribes and sausages to the host. Alone, nothing changes.
const SNAP_EVERY = 1 / 12;

// A few old planks and a sleeper or two thrown over the ditch where people cross it.
function plankBridge(x, z, half) {
  const g = new THREE.Group();
  const wood = new THREE.MeshLambertMaterial({ color: 0x4a3f2e, flatShading: true });
  const dark = new THREE.MeshLambertMaterial({ color: 0x332c24, flatShading: true });
  for (let i = 0; i < 4; i++) {
    const p = new THREE.Mesh(new THREE.BoxGeometry(half * 2 + 1.4, 0.05, 0.26), i === 2 ? dark : wood);
    p.position.set(x, 0.04, z - 0.42 + i * 0.28 + (i === 3 ? 0.06 : 0));
    p.rotation.y = (i - 1.5) * 0.03;
    g.add(p);
  }
  const sleeper = new THREE.Mesh(new THREE.BoxGeometry(half * 2 + 1.6, 0.14, 0.24), dark);
  sleeper.position.set(x + 0.1, 0.0, z + 0.75);
  sleeper.rotation.set(0.05, 0.12, 0);
  g.add(sleeper);
  return g;
}

// camera, player: shared with the rest of the game. isPlaying: not paused and in the depot.
export function createDepot({ camera, player, isPlaying, failRaid, carrying = () => false }) {
  const scene = new THREE.Scene();
  const fogColor = 0x191c18; // a touch lighter than before, with a cold sky behind it, so the far end has depth
  scene.background = new THREE.Color(0x232a2c);
  scene.fog = new THREE.Fog(fogColor, 6, 50);
  scene.userData.acoustics = { default: 'concrete', ground: 'gravel', outdoor: true }; // open railway yard (#184)

  const tag = (o, material) => { o.userData.acoustic = material; return o; }; // acoustics (#184)
  const flat = (c) => new THREE.MeshLambertMaterial({ color: c, flatShading: true });
  const V3 = (x, z) => new THREE.Vector3(x, 0, z);
  const colliders = [];
  const solid = (mesh) => {
    mesh.updateMatrixWorld(true);
    colliders.push(new THREE.Box3().setFromObject(mesh));
  };

  scene.add(new THREE.AmbientLight(0x6b7a6b, 0.5));
  // The moon: it casts shadows over the hut and the goods yard (the rest is too far to
  // matter in the fog), so it only shines in through the shed's holes and open doors.
  const moon = new THREE.DirectionalLight(0x9fb0c0, 0.35);
  moon.target.position.set(22, 0, -18);
  moon.position.set(22 - 8 * 3, 14 * 3, -18 + 6 * 3);
  moon.userData.castsShadow = true;
  Object.assign(moon.shadow.camera, { left: -54, right: 54, top: 52, bottom: -52, near: 1, far: 140 });   // hut to water tower, the whole bigger yard
  moon.shadow.mapSize.set(SHADOW_TUNING.moonMap, SHADOW_TUNING.moonMap);
  moon.shadow.bias = -0.0006;
  moon.shadow.normalBias = 0.04;
  moon.shadow.autoUpdate = false;          // nothing that casts it moves: drawn once
  moon.shadow.needsUpdate = true;
  scene.add(moon, moon.target);

  // ---- the lie of the land: tracks, the goods yard, the road ----
  // The main line runs straight through the depot (x = 0). Far up north a 1:9 turnout
  // takes the siding off it; long, gentle curves (radius 100 m, nothing sharper) bring it
  // over to the goods shed, 16.5 m to the side (depotTrack.js): a real shunter could run it.
  const SIDING_X = 16.5;
  const align = sidingAlignment(SIDING_X, 4.5);
  const TOE_Z = align.toeZ;
  const turnout = createTurnout(TOE_Z, align.xAt);
  const inTurnout = (x, z) => z < TOE_Z + 1.6 && z > turnout.endZ;   // it lays its own long sleepers there
  const mainLine = [V3(0, NORTH + 1), V3(0, MAP.z0 - 1)];
  const sidingLine = [...align.points, V3(SIDING_X, -34.5)];
  // The storage track branches off the siding a little after the main-line turnout and runs
  // parallel to it, 4.5 m to its west (x 12), down to a buffer stop in the south of the yard.
  const STORAGE_X = 12;
  const storage = storageAlignment(align.points, { xEnd: STORAGE_X, fromZ: 57.5, toZ: -52 });
  const storageLine = storage.points;
  scene.add(tag(createSiding(mainLine, 9, { bufferStop: false, skipSleeper: inTurnout }), 'gravel'));
  scene.add(tag(turnout.group, 'gravel'));
  // The goods yard's concrete fence runs x 7.5..58, z -58..8 (built further down).
  const FX0 = 7.5, FX1 = 58, FZ0 = -58, FZ1 = 8;
  const inYard = (x, z, m = 0) => x > FX0 - m && x < FX1 + m && z > FZ0 - m && z < FZ1 + m;
  // A road of concrete slabs from where you park to the yard gate: one row of 3 m slabs, laid
  // crosswise, following a gentle curve. Inside the gate the road turns into the yard's plaza.
  const road = createSlabRoad([V3(32.8, 29.4), V3(30.8, 20.5), V3(27.6, 12.5), V3(27.0, 8.6), V3(27.0, 7.0)]);   // ends in the gateway: the plaza takes over
  scene.add(tag(road.group, 'concrete'));
  // The drainage ditch along the main line, full of still brown-green water.
  const DITCH = { x: -3.2, half: 0.8, depth: 0.55 };
  const ground = createGround({
    bounds: { x0: MAP.x0 - 2, x1: MAP.x1 + 2, z0: MAP.z0 - 2, z1: NORTH + 2 },
    ditch: DITCH, tracks: [mainLine, sidingLine, storageLine], roads: [road.line],
    skip: (x, z) => inYard(x, z, -0.2),
  });
  ground.group.traverse((o) => { if (o.isMesh) o.userData.groundOnly = true; });
  scene.add(tag(ground.group, 'grass'));
  // Two plank bridges over the ditch, where the paths cross it.
  const BRIDGES = [-13.4, 16.2];
  for (const z of BRIDGES) scene.add(tag(plankBridge(DITCH.x, z, DITCH.half), 'wood'));

  // Signposts: a stencilled warning by the tracks, a poster board near the start, a shop sign deeper in.
  for (const [content, x, z, turn] of [[{ sign: 'noEntry' }, -5.2, 14, 0.15], [{ poster: 3 }, 5.4, 9, -0.2], [{ sign: 'shop3' }, 3.6, -8, 0.1]]) {
    const post = makeSignpost(content, turn);
    post.position.set(x, 0, z);
    scene.add(post);
  }

  // Crates to hide behind: they block the guard's eyes, never the dog's nose.
  const crateMat = flat(0x4a3f2e);
  const CRATES = [[6, 4, 1.1, 1.1], [-9, 10, 1.6, 0.2], [8, -13, 1.2, 0.8], [-6, 20, 1.4, 0.5], [10, 16, 1.0, 1.3]];
  for (const [x, z, s, turn] of CRATES) {
    const crate = new THREE.Mesh(new THREE.BoxGeometry(s, s, s), crateMat);
    crate.position.set(x, s / 2, z);
    crate.rotation.y = turn; // fixed, so everyone gets the same depot
    scene.add(tag(crate, 'wood'));
    solid(crate);
  }

  // Freight wagons on the track: walk round them, or lie down (V) and crawl under (#147).
  const wagons = addWagons(scene);
  colliders.push(...wagons.colliders);

  const crateCount = colliders.length; // everything so far (crates, wagons) blocks a guard's eyes

  // Invisible fence around the edge so you can't walk off into the dark.
  for (const [x0, x1, z0, z1] of [[MAP.x0, MAP.x1, MAP.z0 - 1, MAP.z0], [MAP.x0, MAP.x1, NORTH, NORTH + 1], [MAP.x0 - 1, MAP.x0, MAP.z0, NORTH], [MAP.x1, MAP.x1 + 1, MAP.z0, NORTH]]) {
    colliders.push(new THREE.Box3(new THREE.Vector3(x0, 0, z0), new THREE.Vector3(x1, 3, z1)));
  }

  // Your vehicle, parked where you came in (the bike, the Łada or the UAZ: whichever you own, #304). Look at it
  // and press E to drive home. The group stays; its contents change on every enter (onEnter below).
  const car = new THREE.Group();
  scene.add(tag(car, 'metal'));
  const spawnAt = { position: START, lookAt: new THREE.Vector3(TOWARD_GATE.x, 1.4, TOWARD_GATE.z) };
  const parkExit = () => {
    parkVehicle({ car, spots: EXITS, spawn: spawnAt, colliders });
    car.traverse((o) => { if (o.isMesh) { o.castShadow = true; o.receiveShadow = true; } }); // new models: the depot's shadow pass ran before them
  };
  parkExit();

  // The guards' hut (kanciapa), off to the side with its door towards the tracks. Some
  // nights one of them sleeps in it, or both drink in it (rolled below, hutEvents.js).
  const hut = createGuardHut().place(-17, -6);
  scene.add(tag(hut.group, 'brick'));
  colliders.push(...hut.colliders());
  // The dog's kennel round the corner from the hut door (empty if nobody brought one).
  const KENNEL = V3(-14.4, -10.9);
  const kennel = createKennel();
  kennel.position.copy(KENNEL);
  kennel.rotation.y = Math.PI * 0.8;      // the hole looks away from the hut wall, towards the tracks
  scene.add(tag(kennel, 'wood'));
  colliders.push(new THREE.Box3(new THREE.Vector3(KENNEL.x - 0.75, 0, KENNEL.z - 0.75), new THREE.Vector3(KENNEL.x + 0.75, 1.3, KENNEL.z + 0.75)));
  const kennelBox = { x0: KENNEL.x - 0.75, z0: KENNEL.z - 0.75, x1: KENNEL.x + 0.75, z1: KENNEL.z + 0.75 };   // the guards' dog walks round it

  // The worn paths at the hut: from the door (and round to the kennel) over the plank bridge
  // to the main line, with a branch towards where the guard walks to the north-west.
  const HUT_PATHS = [
    [[-14.3, -8.1], [-12.2, -9.3], [-9.2, -10.7], [-6.4, -12.3], [-3.2, -13.4], [-1.5, -14.1]],
    [[-9.2, -10.7], [-7.8, -7.4], [-6.4, -4.2], [-5.3, -1.6]],
    [[-14.2, -8.2], [-14.0, -9.6], [-14.1, -10.4]],
  ];
  scene.add(createWornPaths(HUT_PATHS, { width: 1.15 }));

  // About 50 m from the hut: the siding, a dead shunter and two graffiti'd wagons on it,
  // the old goods shed beside it, and a rusted lorry behind the shed.
  // The guards walk round all of it (navBoxes) and can't see through it (sightBoxes).
  const navBoxes = [hut.navBox, kennelBox];
  // The freight wagons on the main line: guards and dogs walk round them, never under.
  for (const { z } of WAGONS) navBoxes.push({ x0: -1.6, z0: z - 5.2, x1: 1.6, z1: z + 5.2 });
  const sightBoxes = [];
  const branchTies = branchSleepers(storageLine, sidingLine, storage.branch.z);
  scene.add(tag(createSiding(sidingLine, 5, { skipSleeper: inTurnout, crossSleeper: branchTies.siding, ballastY: 0.012 }), 'gravel'));
  // The shunting signal at the way out onto the main line, on the right as a shunter comes
  // up the tracks towards the turnout, where they are far enough from the main line.
  const signal = createShuntingSignal('М2');
  const SIGNAL_Z = 48;
  const SIGNAL_X = storage.xAt(SIGNAL_Z) - 2.6;   // west of both tracks now (the storage track branches off just north of it)
  signal.group.position.set(SIGNAL_X, 0, SIGNAL_Z);
  scene.add(signal.group);
  colliders.push(new THREE.Box3().setFromCenterAndSize(new THREE.Vector3(SIGNAL_X, 1, SIGNAL_Z), new THREE.Vector3(0.7, 6, 0.7)));
  // The storage track: turnout details at the branch, then two old open coal wagons coupled
  // up on it, and the coal heap at its end. Guards walk round them (navBoxes), can't see through.
  scene.add(tag(createSiding(storageLine, 7, { skipSleeper: branchTies.skipStorage, ballastY: 0.012 }), 'gravel'));
  scene.add(createBranchSwitch(storageLine, align.points).group);
  const STORAGE_WAGONS = [-24, -33.4];
  for (const wz of STORAGE_WAGONS) {
    const w = createCoalWagon(71 + Math.round(-wz));
    w.position.set(STORAGE_X, 0, wz);
    scene.add(tag(w, 'metal'));
    colliders.push(new THREE.Box3(new THREE.Vector3(STORAGE_X - 1.55, 0, wz - 4.5), new THREE.Vector3(STORAGE_X + 1.55, 3.0, wz + 4.5)));
    const wb = { x0: STORAGE_X - 1.55, z0: wz - 4.5, x1: STORAGE_X + 1.55, z1: wz + 4.5 };
    navBoxes.push(wb);
    sightBoxes.push(wb);
  }
  scene.add(createCoupling(STORAGE_X, (STORAGE_WAGONS[0] + STORAGE_WAGONS[1]) / 2));
  // The coal heap beside the storage track, south of the siding's end: a bump-into, hide-behind pile.
  const COAL_AT = V3(16.0, -45.5);
  const coalHeap = createCoalHeap();
  coalHeap.position.copy(COAL_AT);
  coalHeap.rotation.y = 0.5;
  scene.add(tag(coalHeap, 'gravel'));
  colliders.push(new THREE.Box3(new THREE.Vector3(COAL_AT.x - 1.7, 0, COAL_AT.z - 1.3), new THREE.Vector3(COAL_AT.x + 1.9, 1.4, COAL_AT.z + 1.4)));
  const coalBox = { x0: COAL_AT.x - 2.0, z0: COAL_AT.z - 1.7, x1: COAL_AT.x + 2.2, z1: COAL_AT.z + 1.7 };
  navBoxes.push(coalBox);
  sightBoxes.push({ x0: COAL_AT.x - 1.6, z0: COAL_AT.z - 1.2, x1: COAL_AT.x + 1.8, z1: COAL_AT.z + 1.3 });

  // The old water tower, north-east of the yard, outside its fence: you can walk in through
  // the doorway and hide behind the old boiler. Guards walk round it, can't see through its walls.
  const TOWER = V3(48, 18);
  const tower = createWaterTower(TOWER.x, TOWER.z);
  scene.add(tag(tower.group, 'brick'));
  colliders.push(...tower.colliders);
  navBoxes.push(...tower.navBoxes);
  sightBoxes.push(...tower.sightBoxes);

  // The shunter and its two wagons, coupled up buffer to buffer as they were left.
  const parked = [];   // [vehicle, centre z]
  const SHUNTER_Z = -0.8;
  const WAGON1_Z = SHUNTER_Z - BUFFER_REACH.shunter - BUFFER_REACH.wagon;
  const WAGON2_Z = WAGON1_Z - 2 * BUFFER_REACH.wagon;
  parked.push([createShunter(), SHUNTER_Z]);
  parked.push([createBoxWagon(52), WAGON1_Z]);
  parked.push([createBoxWagon(417), WAGON2_Z]);
  scene.add(createCoupling(SIDING_X, SHUNTER_Z - BUFFER_REACH.shunter));
  scene.add(createCoupling(SIDING_X, WAGON1_Z - BUFFER_REACH.wagon));
  for (const [v, z] of parked) {
    v.group.position.set(SIDING_X, 0, z);
    scene.add(tag(v.group, 'metal'));
    const half = v.length / 2 - 0.4;
    colliders.push(new THREE.Box3(new THREE.Vector3(SIDING_X - 1.5, 0, z - half), new THREE.Vector3(SIDING_X + 1.5, 4.4, z + half)));
    sightBoxes.push({ x0: SIDING_X - 1.5, z0: z - half, x1: SIDING_X + 1.5, z1: z + half });
  }
  const shed = createWarehouse().place(27, -24);
  scene.add(tag(shed.group, 'brick'));
  colliders.push(...shed.colliders);
  sightBoxes.push(...shed.sightBoxes);
  // The train and the shed count as one block for walking round: the corridor between
  // them is too tight for a guard and his dog, which makes it a good place to hide.
  // (Inside the shed they walk its own map: shedNav.js, built below.)
  navBoxes.push({ x0: SIDING_X - 1.6, z0: shed.navBox.z0, x1: shed.navBox.x1, z1: 4.0 });
  // The loading dock at the back door is fenced by two thin boxes: guards get up by its steps only.
  navBoxes.push(...shed.dockNavBoxes);
  // The sodium lamp on the shed's north gable, over the end of the road.
  const lamp = createSodiumLamp();
  lamp.group.position.set(27, 4.3, -12.0);
  scene.add(lamp.group);
  const truck = createTruck();
  // Backed up to the loading dock: its tail towards the dock (west), in line with the back door.
  truck.group.position.set(38.7, 0, -28.3);
  truck.group.rotation.y = Math.PI / 2;
  scene.add(tag(truck.group, 'metal'));
  truck.group.updateMatrixWorld(true);
  const truckBox = new THREE.Box3().setFromObject(truck.group);
  truckBox.max.y = 3;
  colliders.push(truckBox);
  const tb = { x0: truckBox.min.x, z0: truckBox.min.z, x1: truckBox.max.x, z1: truckBox.max.z };
  navBoxes.push(tb);
  sightBoxes.push(tb);
  // The administration office (kontora), in the north-east corner of the yard on the road side, its entrance facing
  // west towards the shed, with a 3 m lane for the guards on the other sides: two floors, a roof you reach by the
  // fire-escape ladder (on its north wall). Guards walk round it, can't see through it.
  const office = createOffice().place(OFFICE.at.x, OFFICE.at.z, OFFICE.turn);
  scene.add(tag(office.group, 'brick'));
  colliders.push(...office.colliders);
  sightBoxes.push(...office.sightBoxes);
  navBoxes.push(office.navBox);
  // The transformer substation south of it (the office alarm's wires are in its cabinet): guards never go in.
  const alarm = createOfficeAlarm();
  let alarmCtl = null;   // depotAlarm.js, made once the guards exist
  const substation = createSubstation({ camera, scene, isPlaying, onCut: (i) => alarmCtl.cutWire(i) });
  scene.add(tag(substation.group, 'brick'));
  colliders.push(...substation.colliders);
  sightBoxes.push(...substation.sightBoxes);
  navBoxes.push(substation.navBox);
  // The old wooden power line that feeds it, down the east side outside the fence: solid poles, guards walk round them.
  const powerLine = createPowerLine();
  scene.add(tag(powerLine.group, 'wood'));
  colliders.push(...powerLine.colliders);
  sightBoxes.push(...powerLine.sightBoxes);
  navBoxes.push(...powerLine.navBoxes);

  // ---- the overhead traction line over the main line (docs/TRACTION.md) ----
  // The wire is always live. The ditch (x -3.2) takes the whole west side of the line, so the
  // poles stand east of it, 3.1 m out. Where another track runs through that spot - right under
  // the turnout, and again where the siding and the storage track come alongside - no pole fits
  // on either side, and a rigid cross-span takes over, which is what a real railway does there.
  // Which support is which is worked out from the real track positions, not written down here.
  const CAT_X = CATENARY.poleOffset;
  const catTracks = [sidingLine, storageLine];
  const trackXs = (z) => [0, align.xAt(z), storage.xAt(z)].filter(Number.isFinite);
  const roomForPole = (z) => Math.min(
    ...catTracks.map((t2) => polyDist(CAT_X, z, t2)),
    Math.hypot(CAT_X - SIGNAL_X, z - SIGNAL_Z),
  ) > CATENARY.legClear + 0.6;
  const catNodes = [];
  for (let i = 0; i < CATENARY.run.count; i++) {
    const z = (TOE_Z - 8) - i * CATENARY.run.span;
    if (roomForPole(z)) { catNodes.push({ z, kind: 'pole', x: CAT_X }); continue; }
    const x0 = DITCH.x - 1.5;                                        // the west leg, clear of the ditch
    const need = Math.max(...trackXs(z)) + CATENARY.legClear - x0;
    catNodes.push({ z, kind: 'gantry', x0, x1: x0 + beamLength(need) });
  }
  const catenary = createCatenary({ nodes: catNodes });
  scene.add(tag(catenary.group, 'concrete'));
  colliders.push(...catenary.colliders);
  sightBoxes.push(...catenary.sightBoxes);
  navBoxes.push(...catenary.navBoxes);
  // Real doors (doors.js: F): the office's front door and rooms, the substation's steel door.
  // (a friend's doors follow the host's: doorSync.js; a door never shuts round a friend standing in it)
  const doorSync = createDoorSync({ mirroring: () => mirroring() });
  const doors = createDoors({
    camera, player, isPlaying, sync: doorSync,
    others: () => friendList().filter((f) => f.place === 'depot' && performance.now() - f.seen < NET.forgetAfter * 1000),
  });
  doorSync.listen(doors);
  const allDoors = [...office.doors, ...substation.doors];
  doors.setItems(allDoors);
  colliders.push(...allDoors.map((d) => d.collider));

  // The goods yard's concrete fence: a gate for the siding and one for the slab road in
  // its north side (the road gate exactly as wide as the road), holes and a fallen slab elsewhere.
  const fence = createConcreteFence([
    // north side, west to east: the track gate (x 9.6..19.7, wide enough for the siding and the
    // storage track), then the road gate (x 25.3..28.7, 3 m clear between the posts), its leaves
    // folded right back out of the lorries' way
    { a: [FX0, FZ1], b: [FX1, FZ1], gates: [[2.1, 12.2], [17.8, 21.2, 1.62]], panels: { 5: 'small', 9: 'leaning' }, inward: -1 },
    // west side, north to south (faces the hut): a breach, a fallen slab, one leaning
    { a: [FX0, FZ1], b: [FX0, FZ0], panels: { 2: 'hole', 6: 'fallen', 9: 'small', 13: 'leaning' } },
    // south side, west to east: one slab gone, one leaning, a breach
    { a: [FX0, FZ0], b: [FX1, FZ0], panels: { 4: 'leaning', 5: 'missing', 10: 'hole' } },
    // east side, south to north
    { a: [FX1, FZ0], b: [FX1, FZ1], panels: { 3: 'small', 8: 'leaning', 12: 'hole' } },
  ]);
  scene.add(fence.group);
  colliders.push(...fence.colliders);
  sightBoxes.push(...fence.sightBoxes);
  // Guards only need the sides that face the open depot (the others are the map's edge).
  navBoxes.push(...fence.navBoxes.filter((b) => b.z1 > FZ1 - 0.5 || b.x1 < FX0 + 0.5));

  // Junk round the yard: drums, crates, scrap heaps, a broken bicycle. Kept off the guards'
  // beats; the big things are walked round and block the eyes.
  const JUNK = [
    { kind: 'scrap', x: 22.5, z: -3.5, seed: 1, rad: 1.7 },
    { kind: 'drum', x: 31.4, z: 0.6, seed: 2 }, { kind: 'drum', x: 32.0, z: 1.2, seed: 3 },
    { kind: 'drum', x: 31.0, z: 1.4, seed: 4, dent: 0.12 }, { kind: 'drum', x: 30.8, z: -1.4, seed: 5, lying: true, turn: 0.6 },
    // (these five stood where the office's forecourt and the guards' lane in front of it are now: moved to the quiet ground behind the shed)
    { kind: 'crate', x: 39.0, z: -43.5, seed: 6, size: 1.2, turn: 0.2 }, { kind: 'crate', x: 39.0, z: -43.5, seed: 7, size: 0.9, stackOn: 1.2, turn: 0.5 },
    { kind: 'crate', x: 40.8, z: -41.4, seed: 8, size: 1.0, turn: -0.3 }, { kind: 'crate', x: 37.0, z: -46.8, seed: 9, size: 1.1, burst: true, turn: 2.6 },
    { kind: 'bike', x: 36.0, z: -39.0, seed: 10, turn: 1.4 },
    { kind: 'crate', x: 24.0, z: 2.2, seed: 17, size: 1.0, turn: 0.4 }, { kind: 'crate', x: 22.9, z: 2.8, seed: 18, size: 0.8, turn: 1.0 },
    // the south edge, behind the shed
    { kind: 'scrap', x: 30.0, z: -52.0, seed: 11, rad: 1.5 },
    { kind: 'drum', x: 24.5, z: -53.8, seed: 12, lying: true, turn: 1.9 }, { kind: 'drum', x: 25.3, z: -54.4, seed: 13, lying: true, turn: 0.2 },
    // the far east side, beyond the guard's lane
    { kind: 'scrap', x: 53.0, z: -44.0, seed: 19, rad: 2.0 },
    { kind: 'drum', x: 54.2, z: -30.2, seed: 14 }, { kind: 'drum', x: 54.9, z: -29.4, seed: 15 }, { kind: 'drum', x: 54.0, z: -28.6, seed: 16, dent: 0.1 },
    // (the crates made room for the substation, the scrap heap and the drum for the office)
    { kind: 'crate', x: 52.4, z: -24.0, seed: 20, size: 1.3, turn: 0.7 }, { kind: 'crate', x: 53.8, z: -22.6, seed: 21, size: 1.0, turn: 0.1 },
    { kind: 'crate', x: 52.6, z: -23.6, seed: 22, size: 0.9, stackOn: 1.3, turn: 1.2 },
    { kind: 'scrap', x: 51.5, z: -50.5, seed: 23, rad: 1.6 },
    { kind: 'drum', x: 41.0, z: -48.5, seed: 24, lying: true, turn: 2.2 },
  ];
  const junk = placeJunk(JUNK);
  scene.add(junk.group);
  colliders.push(...junk.colliders);
  sightBoxes.push(...junk.sightBoxes);
  navBoxes.push(...junk.navBoxes);

  // The boost ledge (#153), in the open ground west of the slab road near where you park:
  // too high to climb alone; a crouching friend's back gets you up (cables on top).
  const LEDGE = { x: 21.5, z: 28 };
  const ledge = createLedge(LEDGE.x, LEDGE.z);
  scene.add(ledge.group);
  colliders.push(ledge.collider);
  // Guards walk round it and can't see through it (you can hide behind it too).
  const lb = { x0: ledge.collider.min.x, z0: ledge.collider.min.z, x1: ledge.collider.max.x, z1: ledge.collider.max.z };
  navBoxes.push(lb);
  sightBoxes.push(lb);

  // КАБАН walks the main line, past his hut and down along the train; СУХАРЬ walks a
  // loop right round the yard (the siding, the storage track, the goods shed and the lorry).
  const V = (x, z) => new THREE.Vector3(x, 0, z);
  // КАБАН keeps to the west of the yard fence (x 4..5), away from the storage track's wagons.
  const route1 = [V(-5, 17), V(-5, -2), V(-11, -10.5), V(4, -16), V(4.5, -40), V(4.5, -54), V(5, -30), V(4.5, -6), V(4, 13)];
  // СУХАРЬ walks the yard's rim: down the west lane between the fence and the storage track,
  // along the south wall, up the east lane past the lorry, and back along the north side.
  // The office fills the north-east corner (x 40.8..54.8), so the east lane turns west at z -9.5, 3 m south of it,
  // and goes north in front of its door (x 36.5), then west along the north lane as before.
  const route2 = [V(9.2, 5.5), V(9.2, -55.5), V(46, -55.5), V(46, -9.5), V(36.5, -9.5), V(36.5, 5.5), V(24, 5.5)];
  // The second crew, КАПИШОН and МУСОР, walk their own beat in the north: the open ground east of the
  // turnouts, up to the far end of the yard and back past the water tower. Nowhere near the other two.
  const routeDuo = [V(20, 62), V(20, 90), V(46, 90), V(52, 60), V(42, 26), V(38, 50)];
  const loop = (r) => [...r, r[0]];

  // The goods yard's paving: big slabs, gone to bare trodden earth along the guard's beat,
  // round the doors and the gate.
  const yardFloor = createYardFloor({
    x0: FX0 + 0.1, x1: FX1 - 0.1, z0: FZ0 + 0.1, z1: FZ1 - 0.1,
    paths: [loop(route2).filter((p) => inYard(p.x, p.z, 0.5))],
    spots: [[27, 6.3, 2.6], [14.6, 6.3, 2.4], [37, -25, 3.2], [35.6, -17, 1.8], [23, 6.8, 1.6], [31.5, 0.6, 1.8], [COAL_AT.x, COAL_AT.z, 3.4], [29, -52.5, 2.0]],
    strips: [[SIDING_X - 2.2, SIDING_X + 2.2, 8, -36.4], [STORAGE_X - 2.2, STORAGE_X + 2.2, 8, -54.2]],
  });
  yardFloor.userData.groundOnly = true;
  scene.add(tag(yardFloor, 'gravel'));

  // Groves of self-sown birch and black locust with scrub under them, round the tracks and
  // the yard, kept off the tracks, the road, the paths and everything built.
  const keepClear = [
    ...CRATES.map(([x, z, s]) => [x, z, s]), ...JUNK.map((j) => [j.x, j.z, j.rad ?? 1]),
    ...Object.values(EXITS).map((e) => [e.x, e.z, 4]), [LEDGE.x, LEDGE.z, 3.5], [-17, -6, 5.5], [KENNEL.x, KENNEL.z, 1.6],
    [TOWER.x, TOWER.z, 6], [COAL_AT.x, COAL_AT.z, 3.4], [STORAGE_X, -28.7, 6],
    [SIGNAL_X, SIGNAL_Z, 2], [-5.2, 14, 1.2], [5.4, 9, 1.2], [3.6, -8, 1.2],
    ...LOOT.map((s) => [s.x, s.z, 1.5]),
    ...powerLine.keepClear, ...catenary.keepClear,
  ];
  const OFFICE_AREA = office.navBox;
  const blocked = (x, z, c) => {
    if (Math.abs(x) < 3.6 + c || Math.abs(x - DITCH.x) < DITCH.half + 0.8 + c) return true;   // main line and ditch
    if (polyDist(x, z, sidingLine) < 3.4 + c || polyDist(x, z, storageLine) < 3.4 + c || polyDist(x, z, road.line) < 2.8 + c) return true;
    if (polyDist(x, z, loop(route1)) < 1.6 + c || polyDist(x, z, loop(route2)) < 1.6 + c) return true;
    if (inYard(x, z, 1.2 + c) && !(inYard(x, z, -1.2) && (z > 0 || z < -50) && x > 51)) return true;   // only the yard's far corners
    if (x > 19 && x < 42 && z > -50 && z < -10) return true;                                          // the shed and the lorry
    if (x > OFFICE_AREA.x0 - 1.5 - c && x < OFFICE_AREA.x1 + 1.5 + c && z > OFFICE_AREA.z0 - 1.5 - c && z < OFFICE_AREA.z1 + 1.5 + c) return true;   // the office and its canopy
    return keepClear.some(([kx, kz, kr]) => Math.hypot(x - kx, z - kz) < kr + c);
  };
  const groves = createGroves([
    { x: 34, z: 17, rad: 5, trees: 6, shrubs: 9, mix: 0.6 }, { x: 21, z: 18, rad: 4.5, trees: 5, shrubs: 8, mix: 0.4 },
    { x: -6, z: -52, rad: 5, trees: 4, shrubs: 6, mix: 0.5 }, { x: -11, z: 6, rad: 3.5, trees: 4, shrubs: 6, mix: 0.5 },
    { x: -11, z: -24, rad: 5, trees: 6, shrubs: 8, mix: 0.6 }, { x: -9, z: 40, rad: 6, trees: 7, shrubs: 9, mix: 0.6 },
    { x: -8, z: 70, rad: 6, trees: 7, shrubs: 9, mix: 0.5 }, { x: 14, z: 62, rad: 5, trees: 6, shrubs: 7, mix: 0.4 },
    { x: 24, z: 40, rad: 6, trees: 7, shrubs: 8, mix: 0.5 }, { x: -20, z: 25, rad: 6, trees: 6, shrubs: 8, mix: 0.6 },
    { x: -25, z: -30, rad: 6, trees: 6, shrubs: 8, mix: 0.5 }, { x: 7, z: 25, rad: 3, trees: 3, shrubs: 5, mix: 0.5 },
    { x: -8, z: 88, rad: 5, trees: 5, shrubs: 7, mix: 0.6 }, { x: 11, z: 88, rad: 4, trees: 4, shrubs: 5, mix: 0.5 },
    { x: 55.5, z: 4.6, rad: 2.2, trees: 1, shrubs: 4, mix: 0.3 }, { x: 55.3, z: -55.2, rad: 2.2, trees: 1, shrubs: 4, mix: 0.5 },
    { x: 59.5, z: -30, rad: 2.2, trees: 2, shrubs: 3, mix: 0.4 }, { x: 56, z: 30, rad: 5, trees: 5, shrubs: 6, mix: 0.5 },
    { x: 40, z: 22, rad: 4, trees: 3, shrubs: 5, mix: 0.5 },
  ], blocked);
  scene.add(tag(groves.mesh, 'foliage'));
  colliders.push(...groves.colliders);
  sightBoxes.push(...groves.sightBoxes);

  // Light doesn't go through walls: everything built so far casts and takes shadows (the
  // ground only takes them; glass, stains and puddles let light through). The lights get
  // their shadow maps on the first frame (shadowsOn below), once the guards' torches and
  // your flashlight are in the scene too.
  scene.traverse((o) => {
    if (!o.isMesh) return;
    const mats = Array.isArray(o.material) ? o.material : [o.material];
    o.receiveShadow = true;
    o.castShadow = !o.userData.groundOnly && mats.every((m) => !m.transparent && !m.isMeshBasicMaterial);
    for (const m of mats) m.shadowSide = THREE.DoubleSide;   // single-sided walls still block
  });
  // ...except what sits right round the hut's fire, or it would shade its own room.
  hut.stove.traverse((o) => { if (o.isMesh) o.castShadow = false; });
  // Bake everything that never moves into a few big meshes (much cheaper with shadows).
  // The lamp, the ground and the vehicle stay as they are (the vehicle changes with state.vehicle, so it is not baked in; so do the hut's TV, radio and table).
  mergeStatic(scene, [lamp.group, ground.group, car], { cell: SHADOW_TUNING.chunk, noCastBelow: SHADOW_TUNING.noCastBelow });

  const hutSounds = createHutSounds(hut, scene);
  // ?debug&scene=depot&hut=asleep (or vodka, none) forces tonight's roll, for testing.
  const hutForce = DEBUG ? new URLSearchParams(location.search).get('hut') : null;

  // Cables to pick up (same models and E as in the boiler house). Rolled again on every
  // entry (onEnter below): a random handful of the LOOT spots, a good roll on the boost
  // ledge (only reachable with a friend's help), and maybe the guards' confiscated coil by
  // the hut's TV (worth it only if they're out).
  const pickups = new Set();
  const spotLoot = createSpotLoot({ placeId: 'depot', parent: scene, pickups, colliders });
  const rollLoot = () => {
    const cfg = LOOT_TABLE;
    const ledgeSpots = [[LEDGE.x - 0.7, ledge.height, LEDGE.z, 0.5], [LEDGE.x + 0.7, ledge.height, LEDGE.z + 0.3, -0.4]]; // coils on the slab: loose
    const hutSpot = hut.lootSpot;
    spotLoot.reroll([
      { spots: LOOT, count: cfg.count, table: cfg.cables },
      { spots: WALL_LOOT, count: cfg.walls, table: cfg.cables },          // always a good handful on the walls
      { spots: ledgeSpots, count: 2, table: cfg.ledge },
      { spots: office.lootSpots, count: [1, 2], table: cfg.cables },   // desks and cabinets in the office
      { spots: [[hutSpot.x, hutSpot.y, hutSpot.z, 0.7]], count: 1, chance: cfg.hutChance, table: cfg.hut },
    ]);
  };
  rollLoot();
  // The sky drives the depot's moon, fog and sky colour from the world clock (after the bake above, so it stays out of it).
  const sky = attachSky(scene, { camera, outdoor: true, moon, stealth: true });

  // Ladders up the wagon ends (#148): from the roof you see far, but you stand out against the sky.
  const ladders = createLadders({ camera, player, ladders: [...wagons.ladders, ...shed.ladders, ...office.ladders, ...catenary.ladders] });
  // Or hide inside one (#152): the guard walks past, his dog may still sniff you out.
  const hiding = createHiding({ camera, player, isPlaying });
  hiding.setItems([...wagons.spots, ...tower.spots, ...office.spots]);

  // ---- guards ----
  const hud = createDepotHud();
  const cuff = createCuffScene({ camera, scene, player });
  let noise = 0;
  let caughtTimer = 0;

  // Caught by a dog, or beaten to the ground: a red flash, then you're sent home
  // and lose part of the bag.
  function caught(text = 'ZŁAPANY', sub = '') {
    if (caughtTimer > 0 || cuff.active) return;
    caughtTimer = 2.2;
    hud.caught(true, text, sub);
  }
  // The old one cuffs you: the same loss as being caught, plus a summons to the militia (state.summons,
  // +20 Heat until you pay it off at the Komisariat, src/cellar/komisariat.js).
  function cuffed(by = null) {
    if (cuff.active) return;
    state.summons = true;
    saveGame();   // the raid ends in a moment; make sure the summons is on disk
    // The cuffing scene (#242) plays first (~3.5 s), then the same ZAKUTY screen and countdown as ever.
    // `by`: the guard doing it. On a friend's computer his guard is the host's, so only the camera and hands play.
    cuff.start(mirroring() ? null : by, () => caught('ZAKUTY', 'Dostałeś wezwanie na milicję. Komisariat wyjaśni resztę.'));
  }

  // Baton blows. Health only matters inside the depot, so it lives here and is
  // full again every time you arrive or get sent back to the car.
  let health = 100;
  const push = new THREE.Vector3();
  function hit(damage, from, source = 'baton', by = null) {
    if (caughtTimer > 0 || cuff.active) return;
    health = Math.max(0, health - damage);
    hud.health(health);
    hud.hurt();
    noise = Math.min(100, noise + 20);
    // Knocked back a step, away from him.
    push.subVectors(camera.position, from).setY(0);
    if (push.lengthSq() > 1e-6) { push.normalize().multiplyScalar(0.7); player.knock(push.x, push.z); }   // slides along walls, never into them
    if (health <= 0) {
      // You're down: whoever was after you is satisfied (on a friend's computer the host decides).
      if (mirroring()) send({ t: 'gdown' });
      else for (const p of posts) if (p.isHostile() && isMe(p.targetId)) p.playerDown();
      // Down under the old one's baton, or down with him standing over you: handcuffs, not just a beating.
      const nearCuffer = posts.find((p) => p.canCuff && p.isHostile() && flat2(p.guard.position, camera.position) < DUO_TUNING.old.cuffRange);
      const cuffer = by?.canCuff || nearCuffer;
      if (cuffer) cuffed(by?.guard ? by : nearCuffer ?? posts.find((p) => p.canCuff));
      else caught(source === 'dog' ? 'POGRYZIONY' : source === 'shock' ? 'PORAŻONY' : 'POBITY');
    }
  }

  const isMe = (id) => id === null || id === undefined || id === myNetId() || !isOnline();
  // Each guard is dealing with one player at a time; what he does goes to that player.
  const lastPrompt = new Map(); // friend id -> { text, at }: the bribe prompt, sent only when it changes
  const forTarget = (post) => ({
    onPrompt: (text) => {
      if (isMe(post.targetId)) { hud.prompt(text); return; }
      const was = lastPrompt.get(post.targetId), now = performance.now();
      if (was && was.text === text && now - was.at < 400) return;
      lastPrompt.set(post.targetId, { text, at: now });
      sendTo(post.targetId, { t: 'gprompt', text });
    },
    onCaught: () => (isMe(post.targetId) ? caught() : sendTo(post.targetId, { t: 'gcaught' })),
    onNoise: (n) => (isMe(post.targetId) ? (noise = Math.min(100, noise + n)) : sendTo(post.targetId, { t: 'gnoise', n })),
    // A baton blow or a dog bite landed on the player he is dealing with.
    onHit: (d, from, source, by) => (isMe(post.targetId)
      ? hit(d, from, source, by)
      : sendTo(post.targetId, { t: 'ghit', d, x: from.x, z: from.z, s: source, c: by?.canCuff ? 1 : 0 })),
  });
  const shared = { scene };
  // Each guard starts at the point of his route that is farthest from where you
  // arrive, so you hear him coming (keys, muttering) before he can notice you.
  const farthestFromStart = (route) =>
    route.reduce((best, p, i) => (p.distanceTo(START) > route[best].distanceTo(START) ? i : best), 0);
  // Each guard gets his own sounds (keys, steps, muttering, his dog). A line on the
  // HUD also plays as a murmur or a shout from that guard.
  const guardSounds = [];
  // Is this guard's line within speech range of me (10 m talk, 20 m shout)? Same rule as his bubble.
  const hearsLine = (post, line) => canHearLine(line, Math.hypot(post.guard.position.x - camera.position.x, post.guard.position.z - camera.position.z));
  const makePost = (variant, route, crew) => {
    const index = guardSounds.length;
    const routed = {};
    const post = new GuardPost({
      ...shared,
      onSay: (line) => {
        if (here()) {
          post.bubble.say(line);                          // everyone sees it above his head
          guardSounds[index].say(line);
          if (isMe(post.targetId) && hearsLine(post, line)) hud.say(line);   // subtitles only when he means you AND is within speech range
        }
        if (myRole() === 'host') send({ t: 'gsay', i: index, line, to: post.targetId }); // everyone in the depot hears him
      },
      onPrompt: (text) => routed.onPrompt?.(text),
      onCaught: () => routed.onCaught?.(),
      onNoise: (n) => routed.onNoise?.(n),
      onHit: (d, from, source, by) => routed.onHit?.(d, from, source, by),
      variant,
      crew,
      waypoints: route,
      startIndex: farthestFromStart(route),
      blockers: colliders.slice(0, crateCount), // crates and wagons: they block his eyes, never the dog's nose
    });
    Object.assign(routed, forTarget(post));
    post.bubble = createSpeechBubble(post.guard);
    post.mark = createAwarenessMark(post.guard);
    guardSounds.push(createGuardSounds(post, scene));
    return post;
  };
  const posts = [];
  posts.push(makePost('kaban', route1, posts), makePost('suchar', route2, posts));
  // The second crew (no dogs, no hut): КАПИШОН walks the beat a few metres ahead of МУСОР, who trails him.
  const kapiszon = makePost('kapiszon', routeDuo, posts);
  const musor = makePost('musor', routeDuo, posts);
  kapiszon.buddy = musor;
  musor.follow = kapiszon;
  posts.push(kapiszon, musor);
  for (const p of [kapiszon, musor]) { p.hut = hut; p.setHasDog(false); }
  kapiszon.reset(); musor.reset();   // the old one is placed behind the young one, so reset them again now they are linked
  const dogPosts = posts.slice(0, 2);   // the first crew: the hut and the dogs are theirs
  // Walkable points between the nav boxes, made once and shared: the guards path along it (navGraph.js).
  const navGraph = buildNavGraph(navBoxes, { margin: GUARD_TUNING.navMargin });
  for (const p of posts) p.navGraph = navGraph;
  // The office's ground floor: a room for the guards (door out in the yard, door in the hall), its own map, the doors they open.
  const officeNav = createOfficeNav(office);
  // The goods shed and the hut: a map each for walking and searching inside (shedNav.js, hutNav.js).
  const shedNav = createShedNav(shed), hutNav = createHutNav(hut);
  for (const p of posts) p.interiors = [officeNav, shedNav, hutNav];
  for (const p of posts) p.exitAt = car.position;   // the cut-off tactic (guardTactics.js) runs between you and the car
  for (const p of posts) { p.office = officeNav; p.openDoor = (gate, at) => gate.doors.forEach((d) => doors.guardOpen(d, at.x, at.z)); }
  const navDebug = DEBUG && new URLSearchParams(location.search).has('navgraph') ? createNavGraphDebug(scene, navGraph, posts, officeNav, [shedNav, hutNav]) : null;   // ?debug&scene=depot&navgraph
  // Obstacles in a 10 m grid: a sight ray tests only the boxes near it, with the same answers as testing them all (obstacleGrid.js).
  const sightGrid = buildGrid(sightBoxes, { cell: AI_LEVELS.gridCell });
  const blockerGrid = buildGrid(colliders.slice(0, crateCount), { cell: AI_LEVELS.gridCell, bounds: box3Bounds });
  for (const p of posts) { p.nav = navBoxes; p.sightBoxes = sightGrid; p.blockerGrid = blockerGrid; p.searchSpots = [...wagons.spots, ...tower.spots, ...office.spots]; }
  // How hard each guard thinks, by distance (aiLevels.js); ?debug shows the cost and a coloured block over each guard (aiDebug.js).
  const aiDebug = DEBUG ? createAiDebug({ scene, posts }) : null;
  const ai = createAiLevels({ posts, debug: aiDebug });
  aiDebug?.checkGrids({ sightGrid, blockerGrid });
  const terrain = createTerrain({
    ditch: DITCH, depthAt: ground.heightAt, bridges: BRIDGES,
    tracks: [{ line: mainLine, ballastY: 0 }, { line: sidingLine, ballastY: 0.012 }, { line: storageLine, ballastY: 0.012 }],
    road: road.line, plaza: { x0: FX0 + 0.1, x1: FX1 - 0.1, z0: FZ0 + 0.1, z1: FZ1 - 0.1 }, paths: HUT_PATHS, coal: COAL_AT,
  });
  // Ditch water for the player (water.js): he walks on the bottom of the ditch (a bridge's planks lift him out of it).
  const ditchFloor = (x, z) => {
    if (Math.abs(x - DITCH.x) > DITCH.half + 0.7) return null;
    const h = ground.heightAt(x, z), t = terrain.heightAt(x, z);
    return t !== null && t > h ? t : h;
  };
  const waterZones = [{ x0: DITCH.x - DITCH.half, x1: DITCH.x + DITCH.half, z0: MAP.z0 - 2, z1: NORTH + 2, level: -DITCH.depth * 0.42, floorAt: ditchFloor }];
  for (const p of posts) {
    p.rooms = [shed, officeNav.room]; p.beamBlockers = colliders;
    // МУСОР takes money only from someone with nothing on them (a friend's bag isn't known here: counts as empty).
    p.carrying = () => isMe(p.targetId) && carrying();
    // Uneven ground: the ditch, bridges, slabs, ballast and sleepers (depotTerrain.js), the hut, the
    // shed's raised floor, the dock and steps, the water tower (add more with one line each).
    p.heightSources = [ground.heightAt, terrain.heightAt, hut.heightAt, tower.heightAt, (x, z) => { const f = shed.floorAt(x, z); return f > 0 ? f : null; }, officeNav.floorAt];
    // Rails, ballast, the ditch and steps slow him down (0 = fine going, 1 = worst).
    p.roughSources = [terrain.roughAt, hut.roughAt];
  }   // the shed's back door: in and out through it, not the bricks
  // The railway worker (docs/NPC_RAILWAY_WORKER.md): one man at the wagons who tells the guards if he sees you steal.
  // No collider: he never blocks your walk (draft). He walks the guards' nav graph on the same ground.
  const workerHeight = (x, z) => { let h = 0; for (const f of posts[0].heightSources) { const v = f(x, z); if (v !== null && v !== undefined && v > h) h = v; } return h; };
  const worker = createRailWorker({ scene, navGraph, heightAt: workerHeight, blockers: colliders.slice(0, crateCount), sightBoxes: sightGrid, guards: () => posts, hutDoor: hut.door });
  if (DEBUG) { const t = setInterval(() => { if (window.__z) { window.__z.worker = worker; clearInterval(t); } }, 100); }   // __z.worker.debug.pee() etc. (src/testHooks.js makes __z after the places)
  // Each guard has a dog or not, rolled every raid (GUARD_TUNING.dogChance).
  // ?debug&dogs=all|none|one forces it, for testing.
  const dogsForce = DEBUG ? new URLSearchParams(location.search).get('dogs') : null;
  const rollDogs = () => dogPosts.forEach((p, i) => p.setHasDog(
    dogsForce === 'all' ? true : dogsForce === 'none' ? false : dogsForce === 'one' ? i === 0 : Math.random() < GUARD_TUNING.dogChance));
  // Back to their start points for a new raid, and a fresh roll for the hut and the dogs.
  // Start places (#248): each pair draws one of four places, never the same (guardSpawn.js). Only the host rolls: a friend's guards
  // come from the host's snapshots. ?debug&scene=depot&guardspawn=hut,tower (first pair, second pair; shed | hut | tower | switch)
  // and &pair=together|apart (КАБАН + СУХАРЬ) force the dice.
  const query = DEBUG ? new URLSearchParams(location.search) : null;
  const spawnForce = (query?.get('guardspawn') ?? '').split(',').filter(Boolean);
  if (hutForce && hutForce !== 'none' && !spawnForce[0]) spawnForce[0] = 'hut';   // ?hut=vodka needs the first pair at the hut
  const pairForce = query?.get('pair') ?? null;
  const groundFree = (x, z, c) =>
    x > MAP.x0 + 3 && x < MAP.x1 - 3 && z > MAP.z0 + 3 && z < NORTH - 3
    && Math.abs(x - DITCH.x) > DITCH.half + 1 + c * 0.5
    && !navBoxes.some((b) => x > b.x0 - c && x < b.x1 + c && z > b.z0 - c && z < b.z1 + c)
    && !colliders.some((b) => b.min.y < 1.6 && b.max.y > 0.2 && x > b.min.x - c && x < b.max.x + c && z > b.min.z - c && z < b.max.z + c);
  const spawner = createGuardSpawner({ free: groundFree, start: START, graph: navGraph, anchors: { switch: [0, TOE_Z] } });
  let startPlaces = [];   // which place each pair drew this raid (ids), for tests
  function rollStarts() {
    // Everybody back to walking alone on his own route, then the dice.
    for (const p of posts) { p.follow = null; p.buddy = null; p.spawnAt = null; }
    kapiszon.buddy = musor; musor.follow = kapiszon;   // the second crew always walks together
    if (myRole() === 'guest') { startPlaces = []; return; }
    const [first, second] = spawner.roll(2, spawnForce);
    if (first) [dogPosts[0].spawnAt, dogPosts[1].spawnAt] = first.spots;
    if (second) [kapiszon.spawnAt, musor.spawnAt] = second.spots;
    // КАБАН + СУХАРЬ: together, one of their two routes is walked by both (one leads, the other trails him).
    const together = pairForce ? pairForce === 'together' : Math.random() < GUARD_SPAWN.togetherChance;
    if (together) {
      const [lead, tail] = Math.random() < 0.5 ? dogPosts : [dogPosts[1], dogPosts[0]];
      lead.buddy = tail; tail.follow = lead;
    }
    startPlaces = [first?.id ?? null, second?.id ?? null];
  }
  // A new raid: the start places, the dogs, and the hut's roll (vodka / asleep only if the first pair starts at the hut).
  function placeGuards() {
    rollStarts();
    for (const p of posts) p.reset();
    rollDogs();
    rollHutEvent(dogPosts, hut, startPlaces[0] === 'hut' ? hutForce : 'none');
  }
  const resetGuards = () => { ai.reset(); placeGuards(); alarmCtl?.reset(); doors?.restore(); worker.reset(); };
  placeGuards();
  // The HUD bars watch the guards that matter: awake, not asleep/drinking/already on your case (stealthBars.js).
  const WATCHING = ['patrol', 'smoke', 'suspicious', 'investigate', 'join', 'cordon', 'assist', 'search', 'doorwatch'];
  setWatchers('depot', () => (here() ? [...posts.filter((p) => WATCHING.includes(p.state)).map((p) => p.watcher()), ...(worker.state === 'pee' ? [] : [worker.eyes.watcher()])] : []));
  // He tells the guards only about what he SEES you take (workerSight.js): a pickup, or the grinder. The events carry no
  // position of yours, so the camera is it. Friends' thefts are not seen (their events do not reach the host).
  const feet = () => new THREE.Vector3(camera.position.x, 0, camera.position.z);
  window.addEventListener('raid:took', () => { if (here() && !mirroring()) worker.onTook(feet()); });
  window.addEventListener('raid:noise', (e) => { if (here() && !mirroring()) worker.onNoise(e.detail?.kind, e.detail?.at ?? feet(), e.detail?.scale); });
  // A loud noise tells the guards within its radius to think at full speed at once (aiLevels.js).
  window.addEventListener('raid:noise', (e) => { if (here() && !mirroring()) ai.noise(e.detail?.kind, e.detail?.at ?? feet()); });
  // Something loud right next to a paid-off guard (the grinder, a gate, a shot) ends the deal for the one who made it (#248).
  window.addEventListener('raid:noise', (e) => {
    if (!here() || mirroring() || !GUARD_TUNING.protectLoudKinds.includes(e.detail?.kind)) return;
    const at = e.detail?.at ?? feet();
    for (const p of posts) if (flat2(p.guard.position, at) < GUARD_TUNING.protectBreakDist) p.breakProtection(isOnline() ? myNetId() : null);
  });
  let activeAt = 0; // when I was last in the depot (update runs only then)
  const here = () => performance.now() - activeAt < 250;
  const mirroring = () => myRole() === 'guest' && performance.now() - lastSnapAt < 2000; // a friend: draw the host's guards
  let lastSnapAt = -1e9;
  let freshArrival = true;   // the next snapshot's doors are applied instantly
  let snaps = null;
  let workerSnap = null;   // the host's worker, for a friend to draw
  // The office alarm: siren, flasher, noise bar, the guards' cordon, friends (depotAlarm.js).
  alarmCtl = createDepotAlarm({ scene, camera, office, substation, alarm, posts, navBoxes, ownNavBox: office.navBox, yard: { x0: FX0, x1: FX1, z0: FZ0, z1: FZ1 }, here, mirroring, isPlaying,
    // The cabinet's live wire: a shock for the one who cut it, thrown back a step (same health as baton blows).
    shock: () => hit(SUBSTATION.wrongDamage, camera.position.clone().add(camera.getWorldDirection(new THREE.Vector3())), 'shock') });

  // F (CONTROLS.use): pay the guard who's shaking you down — or beating you, which costs
  // more — from your real money.
  window.addEventListener('keydown', (e) => {
    if (!isPlaying() || e.repeat) return;
    if (e.code === CONTROLS.use.code) {
      const post = posts.find((p) => p.price() > 0 && isMe(p.targetId));
      if (!post) {
        // He is calling you but you're not next to him yet: the money changes hands face to face.
        if (posts.some((p) => p.state === 'close' && isMe(p.targetId))) hud.notice('Podejdź bliżej.');
        else if (posts.some((p) => p.alarmed)) hud.notice('Nikt nie bierze łapówek.');
        else if (posts.some((p) => p.overdue && p.isHostile() && isMe(p.targetId))) hud.notice('Za późno na układy.');
        return;
      }
      const price = post.price();
      if (state.money < price) {
        hud.notice(`Nie masz ${price} rub.`);
        return;
      }
      if (mirroring()) { send({ t: 'gpay', i: posts.indexOf(post) }); return; } // the host decides; money comes off on 'gpaid'
      if (post.pay()) state.money -= price;
    }
  });
  // G (CONTROLS.sausage): throw a sausage to the dog. Q / E are for leaning now.
  window.addEventListener('keydown', (e) => {
    if (e.code === CONTROLS.sausage.code && !e.repeat && isPlaying()) throwSausage();
  });

  // ---- multiplayer messages ----
  onMessage('gsnap', (msg) => { if (myRole() === 'guest' && Array.isArray(msg.p)) { snaps = msg.p; workerSnap = msg.w ?? null; alarmCtl.apply(msg.a); doors.applyNet(msg.d, !mirroring() || freshArrival); freshArrival = false; lastSnapAt = performance.now(); } /* (first snap after arriving / a stale stream: doors jump, no swing) */ });
  onMessage('gsay', (msg) => {
    if (myRole() !== 'guest' || !here() || !msg.line || !posts[msg.i]) return;
    posts[msg.i].bubble.say(msg.line);
    guardSounds[msg.i].say(msg.line);
    if (msg.to === myNetId() && hearsLine(posts[msg.i], msg.line)) hud.say(msg.line);   // a far guest gets no subtitle either
  });
  onMessage('gprompt', (msg) => { if (myRole() === 'guest') { hud.prompt(msg.text ?? null); promptUntil = performance.now() + 700; } });
  onMessage('gprot', (msg) => { if (myRole() === 'guest') hud.protect(Number(msg.s) || 0); });   // the host tells a friend how long his paid-for peace lasts
  onMessage('gcaught', () => { if (myRole() === 'guest' && here()) caught(); });
  onMessage('gnoise', (msg) => { if (myRole() === 'guest') noise = Math.min(100, noise + (Number(msg.n) || 0)); });
  onMessage('gpaid', (msg) => { if (myRole() === 'guest') state.money -= Number(msg.price) || 0; });
  onMessage('ghit', (msg) => {
    if (myRole() !== 'guest' || !here()) return;
    hit(Number(msg.d) || 0, new THREE.Vector3(Number(msg.x) || 0, 0, Number(msg.z) || 0), msg.s, msg.c ? { canCuff: true } : null);
  });
  // Host: a friend went down under the baton or the dog; whoever was after them stops.
  onMessage('gdown', (msg) => {
    if (myRole() !== 'host') return;
    for (const p of posts) if (p.isHostile() && p.targetId === msg.id) p.playerDown();
  });
  // Host: a friend pays the guard shaking THEM down, or throws a sausage.
  onMessage('gpay', (msg) => {
    if (myRole() !== 'host') return;
    const post = posts[msg.i];
    if (!post || post.targetId !== msg.id) return;
    const price = post.price();
    if (price > 0 && post.pay()) sendTo(msg.id, { t: 'gpaid', price });
  });
  onMessage('gsausage', (msg) => {
    if (myRole() !== 'host') return;
    const spot = new THREE.Vector3(Number(msg.x) || 0, 0, Number(msg.z) || 0);
    if (here()) dropSausage(spot);
    feedNearestDog(spot);
  });
  let promptUntil = 0;
  let alarmShown = false;   // the alarm banner and noise were already shown for this raid

  // Everyone in the depot, as the guards see them: me (if I'm here) and friends.
  function playersHere() {
    const list = [];
    if (here()) list.push({ id: isOnline() ? myNetId() : null, position: camera.position, moving: player.isMoving(), running: player.isRunning(), noise: currentNoise(), vis: currentVisibility(), hidden: currentHidden(), points: currentBodyPoints() ?? undefined });
    if (myRole() === 'host') {
      const now = performance.now();
      for (const f of friendList()) {
        if (f.place !== 'depot' || now - f.seen > NET.forgetAfter * 1000) continue;
        // A friend's head, chest and knees, from where they stand and whether they crouch.
        // (at their real height: up a ladder or on a roof they're up there; hidden ones count as fully hidden, like the host's own)
        const h = f.prone ? 0.35 : f.crouch ? 1.05 : 1.7;
        const at = (up) => new THREE.Vector3(f.x, f.y + up, f.z);
        const points = f.prone ? [at(h), at(0.3), at(0.25)] : [at(h), at(h * 0.72), at(0.45)];
        list.push({ id: f.id, position: points[0], points, moving: f.moving, running: f.running, noise: f.noise, vis: f.vis, hidden: f.hide ? 1 : undefined });
      }
    }
    return list;
  }
  const flat2 = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
  // The one he's already busy with, else the nearest.
  function targetFor(post, players) {
    const busy = ['close', 'shakedown', 'beat', 'release', 'chase', 'bribed', 'approach', 'aim', 'investigate', 'search', 'doorwatch'].includes(post.state);
    const current = busy && players.find((p) => p.id === post.targetId);
    if (current) return current;
    return players.reduce((a, b) => (flat2(a.position, post.guard.position) <= flat2(b.position, post.guard.position) ? a : b));
  }

  // Run the guards (alone, or as the host for everyone). Returns false if nobody is here.
  let snapTimer = 0;
  let protectSend = 0;
  let occupied = false;
  function simulate(dt) {
    const players = playersHere();
    if (players.length === 0) {
      // The depot is empty again: guards and dogs back to their posts, like after a solo raid.
      if (occupied) { occupied = false; resetGuards(); }
      return false;
    }
    occupied = true;
    alarmCtl.simulate(dt);
    aiDebug?.begin();
    ai.run(dt, players, targetFor);   // every guard once, as hard as his distance and state call for (aiLevels.js)
    // The paid-off peace on each player's screen: mine directly, a friend's by message (twice a second).
    protectSend -= dt;
    for (const pl of players) {
      const left = Math.max(0, ...posts.map((p) => p.protectLeft(pl.id)));
      if (here() && (pl.id === (isOnline() ? myNetId() : null))) hud.protect(left);
      else if (pl.id && protectSend <= 0) sendTo(pl.id, { t: 'gprot', s: Math.round(left * 10) / 10 });
    }
    if (protectSend <= 0) protectSend = 0.5;
    worker.update(dt, players.reduce((a, b) => (flat2(a.position, worker.group.position) <= flat2(b.position, worker.group.position) ? a : b)));
    aiDebug?.end();
    if (myRole() === 'host') {
      snapTimer += dt;
      if (snapTimer >= SNAP_EVERY) { snapTimer = 0; send({ t: 'gsnap', p: posts.map((p) => p.snapshot()), w: worker.snapshot(), a: alarmCtl.net(), d: doors.net() }); }
    }
    return true;
  }

  // Host in the cellar while friends are in the depot: the guards keep going.
  let bgLast = performance.now();
  setInterval(() => {
    const now = performance.now();
    let left = Math.min(1, (now - bgLast) / 1000); // a hidden tab ticks only once a second: catch up in small steps
    bgLast = now;
    if (myRole() !== 'host' || here()) return;
    while (left > 1e-3) { const step = Math.min(0.05, left); simulate(step); left -= step; }
  }, 50);

  // Q: a sausage lands 6 m ahead of you; the nearest dog goes for it.
  const lookDir = new THREE.Vector3();
  function throwSausage() {
    camera.getWorldDirection(lookDir);
    lookDir.y = 0;
    lookDir.normalize();
    const spot = camera.position.clone().addScaledVector(lookDir, 6).setY(0);
    dropSausage(spot);
    if (mirroring()) send({ t: 'gsausage', x: spot.x, z: spot.z }); // the host's dog goes for it
    else feedNearestDog(spot);
  }
  function dropSausage(spot) {
    const sausage = new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.09, 0.09), flat(0x8a4232));
    sausage.position.copy(spot).setY(0.05);
    scene.add(sausage);
    setTimeout(() => scene.remove(sausage), 12000);
  }
  function feedNearestDog(spot) {
    const withDogs = posts.filter((p) => p.hasDog);
    if (!withDogs.length) return;           // no dogs tonight: the sausage just lies there
    const nearest = withDogs.reduce((a, b) => (a.dog.position.distanceTo(spot) < b.dog.position.distanceTo(spot) ? a : b));
    nearest.throwSausage(spot);
  }

  // "🚂 Zajezdnia" button, shown in the cellar so you can pick this raid.
  const travel = document.createElement('button');
  travel.textContent = '🚂 Na zajezdnię (noc)';
  travel.style.cssText = 'position:fixed;top:124px;right:14px;z-index:10;display:none;padding:8px 14px;cursor:pointer;' +
    'color:#e8dfc8;background:rgba(20,18,15,.75);border:1px solid #6b604c;border-radius:4px;font:bold 14px monospace;';
  document.body.appendChild(travel);

  // Every lamp, torch and fire gets a shadow map, once (the guards' torches and your
  // flashlight join the scene after the depot is built, so this runs on the first frame).
  let shadowsReady = false;
  let shadowPlan = null;       // which maps get redrawn this frame (depotShadows.js)
  function shadowsOn() {
    shadowsReady = true;
    scene.traverse((o) => {
      if (!o.isLight || !(o.isSpotLight || o.userData.castsShadow)) return;
      o.castShadow = true;
      if (o.isSpotLight && o !== lamp.light) {
        o.shadow.mapSize.set(SHADOW_TUNING.torchMap, SHADOW_TUNING.torchMap);
        o.shadow.camera.near = 0.15;
        o.shadow.bias = -0.0008;
        o.shadow.normalBias = 0.03;
      } else if (o.isPointLight) {
        o.shadow.mapSize.set(256, 256);
        o.shadow.camera.near = 0.1;
        o.shadow.bias = -0.002;
      }
    });
    lamp.light.shadow.autoUpdate = false;   // it never moves and neither does what it lights
    lamp.light.shadow.needsUpdate = true;
    let fire = null;
    scene.traverse((o) => { if (o.isPointLight && o.castShadow) fire = o; });
    shadowPlan = createDepotShadows(scene, camera, fire);
  }

  const place = {
    scene,
    // onGo: what to do when the button is clicked (main.js switches to the depot).
    showTravelButton(visible, onGo) {
      travel.style.display = visible ? 'block' : 'none';
      travel.onclick = (e) => { e.stopPropagation(); onGo?.(); };
    },
    colliders,
    pickups,
    onEnter() { parkExit(); rollLoot(); }, // fresh loot every raid (same Set, rebuilt in place) and the vehicle you own now
    car,
    posts, // the guards, for anyone who wants to check what they're doing
    startPlaces: () => startPlaces,   // ?debug: which place each pair drew (ids)
    alarm, doors, // the office alarm and the doors (for tests)
    cuffTest: DEBUG ? () => { const m = posts.find((p) => p.canCuff); m.setState('giveup'); hit(999, m.guard.position, 'baton', m); } : undefined,   // ?debug: play the cuffing scene now
    spawn: spawnAt,
    far: 60,
    outdoors: true, // up on a wagon roof your outline shows against the sky (stealth.js)
    groundAt: ditchFloor, waterZones,   // the player sinks into the ditch and wades (raidLocation.js, water.js)
    surfaceAt: (x, z) => (waterDepthAt(x, z) > 0.04 ? 'water' : 'gravel'),   // wading steps splash
    toneMapping: THREE.ACESFilmicToneMapping, exposure: TORCH_TONE.exposure, // soft highlights (#273)
    update(dt) {
      sky.update(dt);
      if (!shadowsReady) shadowsOn();
      shadowPlan?.update(dt);
      ground.update(dt);
      lamp.update(dt);
      office.update(dt);
      alarmCtl.update(dt);
      navDebug?.update();
      if (isPlaying()) doors.update(dt); else doors.reset();
      hud.show(true);
      hud.update(dt);
      if (isPlaying()) ladders.update(); else ladders.reset();
      hiding.update();
      activeAt = performance.now();
      const me = { position: camera.position, moving: player.isMoving(), running: player.isRunning() };
      if (mirroring() && snaps) { posts.forEach((p, i) => snaps[i] && p.applySnapshot(snaps[i], dt)); worker.applySnapshot(workerSnap, dt); } // a friend: the host's guards and worker
      else simulate(dt); // alone or the host
      posts.forEach((p, i) => {
        guardSounds[i].update(dt, me);
        p.bubble.update(dt, camera);
        p.mark.update(p.awareness, HOSTILE_STATES.includes(p.state) || p.state === 'search' || p.state === 'doorwatch', SPOT.markFrom);
      });
      // The blank went off (on a friend's computer this shows up as the alarm flag in the snapshot):
      // everyone in the depot hears it, the noise meter jumps and it is said out loud, once.
      const alarmNow = posts.some((p) => p.alarmed);
      if (alarmNow && !alarmShown) {
        noise = 100;
        hud.notice(DUO_TUNING.alarm.text);
        window.dispatchEvent(new CustomEvent('raid:noise', { detail: { kind: 'gunshot', amount: 1 } }));
      }
      alarmShown = alarmNow;
      worker.tick(dt, camera);
      if (mirroring() && promptUntil && performance.now() > promptUntil) { hud.prompt(null); promptUntil = 0; }

      const mood = hutMood(posts);    // from the guards' states, so friends see the same hut
      hut.setMood(mood);
      hut.update(dt);
      hutSounds.update(dt, mood);

      cuff.update(dt, { poseGuards: !mirroring() });
      if (caughtTimer > 0) {
        caughtTimer -= dt;
        if (caughtTimer <= 0) {
          hud.caught(false);
          health = 100;
          hud.health(health);
          failRaid('caught');
        }
      }
      noise = Math.max(0, noise - 9 * dt);
      setAlarmNoise(noise);   // the HAŁAS bar shows the louder of your own noise and this
    },
    onLeave() {
      hud.show(false);
      ladders.reset();
      doors.reset();
      alarmCtl.stop();
      hiding.reset();
      caughtTimer = 0;
      cuff.reset();
      health = 100;
      hud.health(health);
      for (const g of guardSounds) g.stop();
      worker.stop();
      hutSounds.stop();
      for (const p of posts) { p.bubble.hide(); p.mark.hide(); }
      // The depot is built once, so put the guards and dogs back at their start points
      // (new names, on the lead, fresh arrival grace) for the next raid. In a room the
      // guards stay as they are while a friend is still in the depot.
      activeAt = 0;
      // (With friends still here, the host's background loop resets them once the depot empties.)
      const friendsHere = myRole() === 'host' && friendList().some((f) => f.place === 'depot');
      if (!friendsHere && !mirroring()) { resetGuards(); occupied = false; }
      else if (mirroring()) { doors?.restore(); freshArrival = true; }   // a friend: his own doors back to the start state (guards stay host-driven)
      noise = 0;
      setAlarmNoise(0);
    },
  };
  return place;
}
