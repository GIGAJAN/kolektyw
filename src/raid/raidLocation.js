// The wiring every raid location shares, so a location file only has to
// describe its own place. A location is { id, name, create(ctx) } where
// ctx = { camera, player, isPlaying } and create() returns:
//   scene, colliders, pickups (Set of cable models), car, spawn  (required)
//   far, toneMapping, exposure                                   (optional, as in views.js)
//   extraction: true   adds the walk-up-to-the-car exit ring     (optional)
//   update(dt), onLeave()                                        (optional extras)
// Anything else it returns (e.g. showTravelButton) is passed through to views.js.
// This adds: picking cables into the bag, "[E] Odjedź do piwnicy" at the car,
// flashlight, raid timer, bag readout, and cleaning up when you leave.
import * as THREE from 'three';
import { createBag } from './bag.js';
import { createPickupSystem } from './pickup.js';
import { createExtraction } from './extraction.js';
import { createRaidTimer, flashlightStrength } from './raidTimer.js';
import { createFlashlight } from './flashlight.js';
import { createInteraction } from '../interact.js';
import { advanceDay } from '../market/prices.js';

// One bag and one raid clock for all locations (you are only ever on one raid).
// goHome: switches to the cellar. isActive(id): is that location the current place?
export function createRaidRuntime({ camera, player, scrapyard, goHome, isActive }) {
  // What you carry on this raid; it goes to the cellar when you get out.
  const bag = createBag();

  // Getting out: walk to your car and press E. Everything in the bag goes to
  // the cellar.
  let headingHome = false; // so pressing E twice during the fade doesn't count two nights
  function driveHome() {
    if (headingHome) return;
    headingHome = true;
    setTimeout(() => (headingHome = false), 1000);
    bag.unloadToCellar();
    advanceDay(); // a raid takes the night: tomorrow the scrapyard has new prices
    goHome();
  }

  // Raid time: a watch and a flashlight battery. When it runs out you're sent
  // home (for now with everything in the bag; losing part of it is #28).
  const timer = createRaidTimer({ onTimeUp: driveHome });

  // Turns a location definition into a "place" for views.js.
  function build(location) {
    const isPlaying = () => isActive(location.id) && player.isActive();
    const made = location.create({ camera, player, isPlaying });
    const { scene } = made;

    const flashlight = createFlashlight(scene); // drains with the timer
    const carUse = createInteraction(camera, made.car, { text: 'Odjedź do piwnicy', onUse: driveHome, maxDistance: 3 });
    // Look at a cable and press E. Only while you're on this raid and playing.
    const pickup = createPickupSystem(camera, scene, made.pickups, bag, isPlaying);
    let extraction = null;
    if (made.extraction) {
      extraction = createExtraction({
        position: made.car.getWorldPosition(new THREE.Vector3()),
        onExtract: driveHome,
        walkIn: false,
      });
      scene.add(extraction.object);
    }

    return {
      ...made,
      switchLabel: '🔥 Do piwnicy',
      switchTo: 'cellar',
      update(dt) {
        if (!timer.running) timer.start(); // the clock starts when you arrive
        timer.update(dt, player.isActive()); // and waits while the game is paused
        flashlight.update(dt, camera, flashlightStrength(timer.battery(), flashlight.time));
        made.update?.(dt);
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
        extraction?.cancel();
        pickup.reset();
        carUse.reset();
        bag.show(false);
        timer.stop();
        flashlight.off();
      },
    };
  }

  return { bag, driveHome, build };
}
