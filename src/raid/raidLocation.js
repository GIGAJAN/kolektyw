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
// (reason: 'caught', 'night', 'residents', 'floor', 'shock', 'mine' or 'radiation', only changes the wording of the note).
// Anything else it returns (e.g. showTravelButton) is passed through to views.js.
// This adds: picking cables into the bag, "[E] Odjedź do piwnicy" at the car,
// flashlight, raid timer, bag readout, and cleaning up when you leave.
import * as THREE from 'three';
import { createBag } from './bag.js';
import { createPickupSystem } from './pickup.js';
import { createExtraction } from './extraction.js';
import { createRaidTimer, flashlightStrength } from './raidTimer.js';
import { createFlashlight, flashlightOn, setFlashlight, toggleFlashlight } from './flashlight.js';
import { createInteraction } from '../interact.js';
import { coolDownHeat } from '../cellar/heat.js';
import { armRaidCheck } from '../cellar/police.js';
import { advanceDay } from '../market/prices.js';
import { createRaidNote } from './raidNote.js';
import { createPlaceSounds } from './sounds/placeSounds.js';
import { playDriveHome, playClick } from './sounds/actionSounds.js';
import { RAID } from '../data/raid.js';
import { ITEMS } from '../data/items.js';

// One bag and one raid clock for all locations (you are only ever on one raid).
// goHome: switches to the cellar. isActive(id): is that location the current place?
export function createRaidRuntime({ camera, player, scrapyard, goHome, isActive }) {
  // What you carry on this raid; it goes to the cellar when you get out.
  const bag = createBag();

  const note = createRaidNote();

  // Getting out: walk to your car and press E (clean: you keep everything), or
  // failRaid() when you're caught / night falls (failed: part of the bag is lost).
  let headingHome = false; // so pressing E twice during the fade doesn't count two nights
  function driveHome({ failed = false, reason = 'night' } = {}) {
    if (headingHome) return;
    headingHome = true;
    setTimeout(() => (headingHome = false), 1000);
    let lost = [];
    if (failed) lost = bag.dropShare(RAID.failDropShare);
    playDriveHome(); // door and engine, heard over the fade to the cellar
    bag.unloadToCellar();
    coolDownHeat(); // the neighbours calm down a bit; before advanceDay(), which autosaves
    armRaidCheck(); // still too hot after the night? The militia will knock in the cellar (#29)
    advanceDay(); // a raid takes the night: tomorrow the scrapyard has new prices
    goHome();
    if (failed) note.show(failNote(reason, lost));
  }
  const failRaid = (reason = 'caught') => driveHome({ failed: true, reason });

  // Raid time: a watch and a flashlight battery. When it runs out you're sent
  // home, minus part of the bag.
  const timer = createRaidTimer({ onTimeUp: () => failRaid('night') });

  // L: flashlight on / off, only while you're on a raid and playing.
  window.addEventListener('keydown', (e) => {
    if (e.code !== 'KeyL' || e.repeat || !timer.running || !player.isActive()) return;
    toggleFlashlight();
    playClick();
  });

  // Turns a location definition into a "place" for views.js.
  function build(location) {
    const isPlaying = () => isActive(location.id) && player.isActive();
    const made = location.create({ camera, player, isPlaying, failRaid });
    const { scene } = made;

    const sounds = createPlaceSounds({ scene, camera, placeId: made.soundsLike ?? location.id }); // footsteps, wind, far-off noises
    const flashlight = createFlashlight(scene); // drains with the timer
    const carUse = createInteraction(camera, made.car, { text: 'Odjedź do piwnicy', onUse: () => driveHome(), maxDistance: 3 });
    // Look at a cable and press E. Only while you're on this raid and playing.
    const pickup = createPickupSystem(camera, scene, made.pickups, bag, isPlaying, { failRaid });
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
      // views.js calls this on every enter, before it reads colliders and spawn:
      // a location that builds itself anew (generator) refills them here, then
      // the exit marker follows the new car spot.
      onEnter() {
        made.onEnter?.();
        pickup.reset();
        extraction?.object.position.copy(made.car.getWorldPosition(new THREE.Vector3()));
      },
      update(dt) {
        if (!timer.running) { timer.start(); setFlashlight(true); } // the clock starts when you arrive, light on
        timer.update(dt, player.isActive(), flashlightOn()); // and waits while the game is paused
        flashlight.update(dt, camera, flashlightStrength(timer.battery(), flashlight.time));
        made.update?.(dt);
        sounds.update(dt, player.isActive());
        bag.show(true); // the bag readout belongs to the raid HUD only
        scrapyard.update();
        extraction?.update(dt, camera.position);
        pickup.update();
        // Only offer "[E] Odjedź" while you're playing, not on the pause screen.
        if (player.isActive()) carUse.update();
        else carUse.reset();
      },
      onLeave() {
        made.onLeave?.();
        sounds.stop();
        extraction?.cancel();
        pickup.reset();
        carUse.reset();
        bag.show(false);
        timer.stop();
        flashlight.off();
      },
    };
  }

  return { bag, driveHome, failRaid, build };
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
  residents: 'Sąsiedzi wezwali milicję, ledwo uciekłeś klatką schodową.',
  shock: 'Poraził cię prąd, ledwo doczołgałeś się do auta.',
  mine: 'Wybuch miny. Ledwo wyczołgałeś się do auta, a część łupu została w polu.',
  radiation: 'Dozymetr oszalał, a ty z nim. Uciekłeś z pokoju, który świeci.',
  floor: 'Podłoga się zarwała i spadłeś, ledwo wyszedłeś o własnych siłach.',
};
