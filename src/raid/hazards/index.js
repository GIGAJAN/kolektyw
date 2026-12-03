// Starts the dangers a generated building has (as listed in its type in
// src/data/generator.js under `hazards`). generatedLocation.js calls start()
// on every enter and stop() on leave; update(dt) runs every frame.
import { createHazardHud } from './hazardHud.js';
import { createResidents } from './residents.js';
import { createRotFloor } from './rotFloor.js';
import { createMines } from './mines.js';
import { createRadiation } from './radiation.js';
import { createPatrol } from './patrol.js';

export function createHazards({ scene, camera, failRaid, isPlaying, colliders }) {
  const hud = createHazardHud();
  let active = [];

  function stop() {
    for (const h of active) h.stop();
    active = [];
    hud.hide();
  }

  return {
    // built: what buildBuilding returned (built.hazards has the positions).
    start(built, typeCfg) {
      stop();
      const want = typeCfg.hazards ?? {};
      const base = { scene, camera, hud, failRaid, isPlaying };
      if (want.residents) active.push(createResidents({ ...base, doors: built.hazards.residentDoors }));
      if (want.mines) active.push(createMines({ ...base, mines: built.hazards.mines }));
      if (want.radiation && built.hazards.hotRooms.length) active.push(createRadiation({ ...base, rooms: built.hazards.hotRooms }));
      if (want.patrol) active.push(createPatrol({ ...base, colliders, route: built.hazards.route, doors: built.doors ?? [] }));
      if (want.rotFloor) active.push(createRotFloor({ ...base, patches: built.hazards.rotPatches }));
    },
    update(dt) { for (const h of active) h.update(dt); },
    stop,
  };
}
