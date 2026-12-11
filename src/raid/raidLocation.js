// The wiring every raid location shares, so a location file only has to
// describe its own place. A location is { id, name, create(ctx) } where
// ctx = { camera, player, isPlaying, failRaid } and create() returns:
//   scene, colliders, pickups (Set of cable models), car, spawn  (required)
//   far, toneMapping, exposure                                   (optional, as in views.js)
//   extraction: true   adds the walk-up-to-the-car exit ring     (optional)
//   update(dt), onLeave()                                        (optional extras)
//   onEnter()  called every time you enter: rebuild contents IN PLACE (same scene,
//              colliders array, pickups Set, spawn and car object; see generator/)
//   soundsLike: id of a place in data/raidSounds.js to borrow its ambience from
// ctx.failRaid(reason) sends you home the hard way: you lose part of the bag
// (reason: 'caught', 'night', 'day' (dawn), 'late' (too tired), 'residents', 'floor', 'shock', 'mine' or 'radiation', only changes the wording of the note).
// Anything else it returns (e.g. showTravelButton) is passed through to views.js.
// This adds: picking cables into the bag, "[F] Odjedź do piwnicy" at the car,
// flashlight, raid timer, bag readout, and cleaning up when you leave.
import * as THREE from 'three';
import { createBag } from './bag.js';
import { peekView } from './keyhole.js'; // while peeking through a keyhole the torch follows that view
import { createPickupSystem } from './pickup.js';
import { createScrapSystem } from './scrapHeaps.js';
import { createExtraction } from './extraction.js';
import { createExitMarkers } from './exitMarkers.js';
import { createScrapCart } from './scrapCart.js';
import { createRaidTimer, flashlightStrength } from './raidTimer.js';
import { markShadowCasters } from './shadowCasters.js';
import { createFlashlight, flashlightOn, setFlashlight, toggleFlashlight, batteryDrain, lightGivesAway } from './flashlight.js';
import { createInteraction } from '../interact.js';
import { createInventory } from './inventory.js';
import { createItemModel } from './itemModel.js';
import { revealCore } from './cableModels.js';
import { measureLight, setSurfaceMap } from './stealth.js';
import { setWaterZones } from './water.js';
import { createStealthEye } from './stealthEye.js';
import { LIGHT, FALL } from '../data/stealth.js';
import { RAID_SOUNDS } from '../data/raidSounds.js';
import { coolDownHeat } from '../cellar/heat.js';
import { armRaidCheck } from '../cellar/police.js';
import { saveGame } from '../state.js';
import { createRaidNote } from './raidNote.js';
import { createPlaceSounds } from './sounds/placeSounds.js';
import { playDriveHome, playClick } from './sounds/actionSounds.js';
import { playUI } from '../audio/audio.js';
import { raidBuffer } from './sounds/raidSounds.js';
import { RAID } from '../data/raid.js';
import { travel } from '../ui/travelCard.js';
import { travelMinutes } from '../cellar/mapAccess.js';
import { PLAYER } from '../data/player.js';
import { ITEMS } from '../data/items.js';

// One bag and one raid clock for all locations (you are only ever on one raid).
// goHome: switches to the cellar. isActive(id): is that location the current place?
export function createRaidRuntime({ camera, player, scrapyard, goHome, isActive }) {
  // What you carry on this raid; it goes to the cellar when you get out.
  const bag = createBag();

  const note = createRaidNote();
  const bars = createStealthEye(); // the drunk's eye under the crosshair: visibility, noise, guard's threshold (one for every raid place)
  let lightTimer = 0;
  let breathTimer = 0; // heavy breathing after a sprint (#139)

  // Getting out: walk to your car and press E (clean: you keep everything), or
  // failRaid() when you're caught / night falls (failed: part of the bag is lost).
  let currentLocation = null; // the location you're on, for the drive home
  let headingHome = false; // so pressing E twice during the fade doesn't count two nights
  let activeCart = null; // the scrap cart of the place you're on (#347)
  function driveHome({ failed = false, reason = 'night' } = {}) {
    if (headingHome) return;
    headingHome = true;
    setTimeout(() => (headingHome = false), 1000);
    let lost = [];
    if (failed) lost = bag.dropShare(RAID.failDropShare);
    playDriveHome(); // door and engine, heard over the fade to the cellar
    bag.unloadToCellar();
    const cartLeft = activeCart?.settle({ failed }).left; // its load comes home only if the cart is near the car
    coolDownHeat(); // the neighbours calm down a bit
    armRaidCheck(); // still too hot after the night? The militia will knock in the cellar (#29)
    if (currentLocation) travel('Droga do piwnicy', travelMinutes(currentLocation)); // the drive back takes as long as the way there, and shows a card
    saveGame(); // new days now come from the world clock passing midnight (src/world/clock.js)
    goHome();
    if (failed) note.show(failNote(reason, lost));
    else if (cartLeft) note.show('Wózek został na miejscu – złom z niego przepadł.');
  }
  const failRaid = (reason = 'caught') => driveHome({ failed: true, reason });

  // Raid time: a watch and a flashlight battery. When it runs out you're sent
  // home, minus part of the bag.
  const timer = createRaidTimer({ onTimeUp: (reason) => failRaid(reason) });

  // Falls (#146): a drop of a couple of metres hurts your leg and you limp slower;
  // the third bad fall in one raid and you just about make it back to the car.
  let injuries = 0;
  const hurt = (n) => { injuries = n; player.setInjuries?.(n); };
  window.addEventListener('raid:fall', () => {
    if (!timer.running || !player.isActive()) return;
    hurt(injuries + 1);
    if (injuries >= FALL.sendHomeAt) { failRaid('legs'); return; }
    note.show(injuries === 1 ? 'Skręciłeś nogę – kulejesz.' : 'Znowu ta noga. Jeszcze jeden upadek i nie dojdziesz.');
  });

  // The inventory screen (I or Tab). Dropping a piece puts it on the floor in front of you.
  let here = null; // { scene, pickups, dropped } of the raid place you're in
  const inventory = createInventory({ bag, onDrop: (id) => here && dropInFront(id, here, camera) });
  window.addEventListener('keydown', (e) => {
    if (!['KeyI', 'Tab'].includes(e.code) || e.repeat || !timer.running || !player.isActive()) return;
    e.preventDefault(); // Tab would otherwise move the browser's focus
    inventory.open();
  });

  // A friend in the same building picked something up: it's gone here too.
  window.addEventListener('net:took', (e) => {
    const { place, netId } = e.detail;
    if (!here || here.id !== place) return;
    const model = [...here.pickups].find((m) => m.userData.netId === netId);
    if (model) { model.removeFromParent(); here.pickups.delete(model); }
  });

  // L: flashlight on / off, only while you're on a raid and playing.
  window.addEventListener('keydown', (e) => {
    if (e.code !== 'KeyL' || e.repeat || !timer.running || !player.isActive()) return;
    toggleFlashlight();
    playClick();
  });

  // Turns a location definition into a "place" for views.js.
  function build(location) {
    const isPlaying = () => isActive(location.id) && player.isActive();
    const made = location.create({ camera, player, isPlaying, failRaid, carrying: () => bag.weight() > 0 });
    const { scene } = made;

    const sounds = createPlaceSounds({ scene, camera, placeId: made.soundsLike ?? location.id }); // footsteps, wind, far-off noises
    const flashlight = createFlashlight(scene); // drains with the timer
    const carUse = createInteraction(camera, made.car, { text: 'Odjedź do piwnicy', onUse: () => driveHome(), maxDistance: 3 });
    // Look at a cable and press F. Only while you're on this raid and playing.
    const cart = createScrapCart({ camera, player, scene, isActive: isPlaying });
    const loader = cart.wrap(bag); // scrap goes onto the cart first when it is near, else into the bag
    const pickup = createPickupSystem(camera, scene, made.pickups, loader, isPlaying, { failRaid });
    // Steel scrap heaps (#338), only in places that have them: hold F at a full heap.
    const scrap = made.scrapHeaps ? createScrapSystem({ camera, scene, heapSet: made.scrapHeaps, bag: loader, isActive: isPlaying }) : null;
    const exitMarkers = createExitMarkers({ camera, target: made.car });
    let extraction = null;
    if (made.extraction) {
      extraction = createExtraction({
        position: made.car.getWorldPosition(new THREE.Vector3()),
        onExtract: () => driveHome(),
        walkIn: false,
      });
      scene.add(extraction.object);
    }

    return {
      ...made,
      switchLabel: '🔥 Do piwnicy',
      switchTo: 'cellar',
      onSwitch: () => driveHome(), // the debug skip button goes the real way too (clock moves, bag unloads)
      // views.js calls this on every enter, before it reads colliders and spawn:
      // a location that builds itself anew (generator) refills them here, then
      // the exit marker follows the new car spot.
      onEnter() {
        made.onEnter?.();
        markShadowCasters(scene); // walls stop the torch
        // Which floor is where: a generated building knows room by room, others have one floor everywhere.
        const floor = made.surface ?? RAID_SOUNDS.places[made.soundsLike ?? location.id]?.surface ?? 'concrete';
        setSurfaceMap(made.surfaceAt ?? (() => floor));
        player.setTerrain?.(made.groundAt ?? null); // sloping ground (the depot ditch)
        setWaterZones(made.waterZones);
        player.setOutdoors?.(!!made.outdoors); // up high outdoors you stand out against the sky
        currentLocation = location;
        here = { id: location.id, scene, pickups: made.pickups, dropped: [] };
        // Number the loot the same way on every computer (same building = same order),
        // so a friend's "I took number 7" means the same piece here.
        let n = 0;
        for (const m of made.pickups) if (m.userData.netId === undefined) m.userData.netId = n++;
        pickup.reset();
        scrap?.reset();
        cart.onEnter({ car: made.car, colliders: made.colliders, groundAt: made.groundAt });
        activeCart = cart;
        extraction?.object.position.copy(made.car.getWorldPosition(new THREE.Vector3()));
      },
      update(dt) {
        if (!timer.running) { timer.start(location.id); setFlashlight(true); hurt(0); } // a fresh raid: legs are fine again // the clock starts when you arrive, light on
        timer.update(dt, player.isActive(), flashlightOn(), batteryDrain()); // and waits while the game is paused
        flashlight.update(dt, peekView.camera ?? camera, flashlightStrength(timer.battery(), flashlight.time), made.colliders);
        // How lit is the spot you're standing on? Not every frame: a few times a second is plenty.
        lightTimer -= dt;
        if (lightTimer <= 0) {
          lightTimer = LIGHT.updateEvery;
          measureLight(scene, camera.position, { own: flashlight.light, flashlightOn: flashlightOn(), givesAway: lightGivesAway(), colliders: made.colliders, aim: camera.getWorldDirection(torchAim) });
        }
        bars.show(true);
        made.update?.(dt);
        bars.update(dt, camera);
        sounds.update(dt, player.isActive());
        bag.show(true); // the bag readout belongs to the raid HUD only
        player.setLoad?.(bag.weight() / PLAYER.bagCapacityKg); // a heavy bag slows you down (#140)
        // Out of breath after a sprint: you hear yourself panting (and so do the guards, see stealth.js).
        const st = player.stamina?.() ?? 1;
        breathTimer -= dt;
        if (st < PLAYER.pantBelow && breathTimer <= 0 && player.isActive()) {
          breathTimer = 1.1 + st * 2;
          playUI(raidBuffer('wheeze'), { volume: 0.35 * (1 - st / PLAYER.pantBelow) + 0.1, rate: 1.25, scene });
        }
        scrapyard.update();
        extraction?.update(dt, camera.position);
        exitMarkers.update();
        pickup.update();
        scrap?.update();
        cart.update();
        // Only offer "[F] Odjedź" while you're playing, not on the pause screen.
        if (player.isActive()) carUse.update();
        else carUse.reset();
      },
      onLeave() {
        exitMarkers.hide();
        sounds.stop(); // first, so a problem in made.onLeave can never leave ambience running
        made.onLeave?.();
        // Whatever you dropped stays behind: gone when you leave.
        for (const m of here?.dropped ?? []) { m.removeFromParent(); made.pickups.delete(m); }
        here = null;
        extraction?.cancel();
        pickup.reset();
        scrap?.reset();
        cart.onLeave();
        if (activeCart === cart) activeCart = null;
        carUse.reset();
        bag.show(false);
        bars.show(false);
        player.setLoad?.(0);
        timer.stop();
        flashlight.off();
        hurt(0);
        player.setOutdoors?.(false);
        player.setTerrain?.(null);
        setWaterZones(null);
      },
    };
  }

  return { bag, driveHome, failRaid, build };
}

// A dropped piece lands on the floor about a metre ahead (closer if a wall is in the way),
// and can be picked up again. You already know what it is, so its cut end shows.
const torchAim = new THREE.Vector3(); // where the torch points, for stealth.js
const _ahead = new THREE.Vector3();
const _ray = new THREE.Raycaster();
function dropInFront(id, { scene, pickups, dropped }, camera) {
  camera.getWorldDirection(_ahead).setY(0).normalize();
  _ray.set(camera.position.clone().setY(0.4), _ahead);
  _ray.far = 1.1;
  _ray.camera = camera; // sprites (signs, glows) need it, or the raycast throws
  const wall = _ray.intersectObjects(scene.children, true)
    .find((h) => !h.object.isSprite && h.object.material?.depthWrite !== false && h.object.material?.visible !== false);
  const dist = wall ? Math.max(0.3, wall.distance - 0.35) : 1.0;
  const model = createItemModel(id);
  model.position.copy(camera.position).addScaledVector(_ahead, dist).setY(0.03);
  model.rotation.y = Math.random() * Math.PI * 2;
  if (ITEMS[id].kind === 'cable') revealCore(model);
  scene.add(model);
  pickups.add(model);
  model.userData.netId = -1; // dropped things are only yours
  dropped.push(model);
}

// Plain Polish text for the note on arrival at home after a failed raid.
function failNote(reason, lost) {
  const start = FAIL_START[reason] ?? FAIL_START.night;
  if (lost.length === 0) return `${start} Na szczęście nic nie niosłeś.`;
  const list = lost.map((l) => `${l.count}× ${ITEMS[l.item].name.toLowerCase()}`).join(', ');
  return `${start} Zgubiłeś: ${list}.`;
}

const FAIL_START = {
  caught: 'Złapali cię, ale uciekłeś.',
  night: 'Zapadła noc, ledwo wróciłeś.',
  day: 'Zrobiło się jasno, a w zajezdni nie ma gdzie się ukryć. Ledwo uciekłeś.',
  late: 'Padasz z nóg. Ledwo dotarłeś do auta.',
  residents: 'Sąsiedzi wezwali milicję, ledwo uciekłeś klatką schodową.',
  shock: 'Poraził cię prąd, ledwo doczołgałeś się do auta.',
  mine: 'Wybuch miny. Ledwo wyczołgałeś się do auta, a część łupu została w polu.',
  radiation: 'Dozymetr oszalał, a ty z nim. Uciekłeś z pokoju, który świeci.',
  legs: 'Trzeci upadek: noga nie wytrzymała, ledwo dokuśtykałeś do auta.',
  floor: 'Podłoga się zarwała i spadłeś, ledwo wyszedłeś o własnych siłach.',
};
