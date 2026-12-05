// Where each pair of guards starts a raid (#248). Four places (GUARD_SPAWN in src/data/guards.js): each pair draws a
// different one, and appears on free ground a few metres away, both men close together. Places whose spot would be
// too near where you arrive (or that have no free ground) are skipped.
// Only the host rolls: a friend's guards come from the host's snapshots (depot.js).
import * as THREE from 'three';
import { GUARD_SPAWN as S } from '../data/guards.js';
import { clear } from './navGraph.js';

const rand = ([a, b]) => a + Math.random() * (b - a);
const shuffle = (list) => { for (let i = list.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [list[i], list[j]] = [list[j], list[i]]; } return list; };

/**
 * free(x, z, clearance): is this ground open (inside the map, off walls, crates, trees, the ditch)?
 * start: where the player arrives. graph: the nav graph, so the two men can walk to each other.
 * anchors: { id: [x, z] } overrides for a place's anchor (the turnout's z is only known in depot.js).
 */
export function createGuardSpawner({ free, start, graph, anchors = {} }) {
  const away = (x, z) => Math.hypot(x - start.x, z - start.z) >= S.minFromStart;

  /** Two men's positions near a place, or null if it has no valid spot. */
  function spotFor(id) {
    const place = S.places[id];
    const [cx, cz] = anchors[id] ?? place.at;
    for (let i = 0; i < S.tries; i++) {
      const a = THREE.MathUtils.degToRad(rand(place.arc)), r = rand(place.ring);
      const x = cx + Math.cos(a) * r, z = cz + Math.sin(a) * r;
      if (!away(x, z) || !free(x, z, S.clearance)) continue;
      for (let j = 0; j < 12; j++) {
        const b = Math.random() * Math.PI * 2, d = rand(S.gap);
        const x2 = x + Math.cos(b) * d, z2 = z + Math.sin(b) * d;
        if (!away(x2, z2) || !free(x2, z2, S.clearance * 0.65)) continue;
        const p = new THREE.Vector3(x, 0, z), q = new THREE.Vector3(x2, 0, z2);
        if (graph && !clear(graph, p, q, 0.3)) continue;   // no wall between the two
        return [p, q];
      }
    }
    return null;
  }

  return {
    ids: Object.keys(S.places),
    /**
     * Rolls a place for each pair. force: ids to use instead of the dice, one per pair (debug).
     * Returns [{ id, spots: [first man, second man] } | null, ...]: null = no place (the pair starts on its route, as before).
     */
    roll(pairs = 2, force = []) {
      const out = [];
      const taken = new Set();
      for (let k = 0; k < pairs; k++) {
        const wanted = force[k] && S.places[force[k]] ? [force[k]] : [];
        for (const id of [...wanted, ...shuffle(this.ids.filter((x) => !wanted.includes(x)))]) {
          if (taken.has(id)) continue;
          const spots = spotFor(id);
          if (!spots) continue;
          taken.add(id);
          out.push({ id, spots });
          break;
        }
        if (out.length <= k) out.push(null);
      }
      return out;
    },
  };
}
