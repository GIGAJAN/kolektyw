// Ladders (#148): look at one and press F to grab it, then W climbs up and S
// climbs down (playerControls.js). At the top you step onto the roof; from the
// roof, look down at the ladder's top and press F to climb back down.
// A ladder is { hit, base, exit, top }: hit = an object to aim at, base = where
// you stand on the rungs (x, z), exit = where you step off on the roof, top = roof height.
import { createInteraction } from '../interact.js';

export function createLadders({ camera, player, ladders }) {
  const uses = ladders.map((ladder) => ({
    up: createInteraction(camera, ladder.hit, { text: 'Wejdź po drabinie', onUse: () => player.startClimb(ladder), maxDistance: 2 }),
    down: createInteraction(camera, ladder.hit, { text: 'Zejdź po drabinie', onUse: () => player.startClimb(ladder), maxDistance: 2.5 }),
    ladder,
  }));
  return {
    // Every frame while playing in this place.
    update() {
      const feet = player.pose?.().feetY ?? 0;
      for (const u of uses) {
        if (player.isClimbing?.()) { u.up.reset(); u.down.reset(); continue; }
        const onTop = feet > u.ladder.top / 2;
        (onTop ? u.down : u.up).update();
        (onTop ? u.up : u.down).reset();
      }
    },
    reset() { for (const u of uses) { u.up.reset(); u.down.reset(); } },
  };
}
