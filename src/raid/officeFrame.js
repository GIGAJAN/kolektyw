// Where the depot office stands and which way it faces. The building is modelled in its own local frame
// (x across, z along, the entrance in the +z wall); this turns that frame into world coordinates, for a
// quarter turn at a time (0, 90, 180 or 270 degrees) so every box stays an exact box and only the extents swap.
// Everything that needs a world position of something on the office (colliders, doors, the alarm zone,
// the substation's cable, the guards' ring) goes through one frame, so a move or a turn is a one-line change
// in src/data/depotOffice.js.
import * as THREE from 'three';
import { OFFICE } from '../data/depotOffice.js';

/** A frame at (x, z) turned by `turn` radians about y (three.js: local +z points to (sin turn, cos turn)). */
export function makeFrame(x, z, turn = 0) {
  const c = Math.round(Math.cos(turn)), s = Math.round(Math.sin(turn));   // exact for quarter turns
  const toWorld = (lx, lz) => ({ x: x + lx * c + lz * s, z: z - lx * s + lz * c });
  const toLocal = (wx, wz) => { const dx = wx - x, dz = wz - z; return { x: dx * c - dz * s, z: dx * s + dz * c }; };
  return {
    x, z, turn, toWorld, toLocal,
    /** A local Box3 as the world Box3 (corners swapped as needed). */
    box(b) {
      const p = toWorld(b.min.x, b.min.z), q = toWorld(b.max.x, b.max.z);
      return new THREE.Box3(new THREE.Vector3(Math.min(p.x, q.x), b.min.y, Math.min(p.z, q.z)), new THREE.Vector3(Math.max(p.x, q.x), b.max.y, Math.max(p.z, q.z)));
    },
    /** A local rectangle { x0, z0, x1, z1 } as the world rectangle. */
    rect(r) {
      const p = toWorld(r.x0, r.z0), q = toWorld(r.x1, r.z1);
      return { x0: Math.min(p.x, q.x), z0: Math.min(p.z, q.z), x1: Math.max(p.x, q.x), z1: Math.max(p.z, q.z) };
    },
  };
}

/** The office as built in depot.js. */
export const OFFICE_FRAME = makeFrame(OFFICE.at.x, OFFICE.at.z, OFFICE.turn);
