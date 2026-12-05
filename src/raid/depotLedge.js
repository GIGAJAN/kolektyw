// The boost ledge (#153): an old concrete loading ramp, 2.2 m high, standing alone in the open.
// Alone you reach about 1.4 m (jump + pull-up), so the cables on top need a friend: they crouch,
// you jump onto their back, then jump again. Nothing climbable stands within 3 m of it.
// Brick plinth (#94543c) under a concrete slab (#8f8d84); flat colours from the moodboard.
import * as THREE from 'three';
import { BOOST } from '../data/net.js';

const lambert = (c) => new THREE.MeshLambertMaterial({ color: c, flatShading: true });

/** x, z: centre. Returns the group, the one collider (its top is where you stand) and the top height. */
export function createLedge(x, z, { w = 3.2, d = 2.4 } = {}) {
  const H = BOOST.ledgeHeight;
  const g = new THREE.Group();
  const add = (mesh, px, py, pz) => { mesh.position.set(px, py, pz); g.add(mesh); return mesh; };
  const box = (bw, bh, bd, c) => new THREE.Mesh(new THREE.BoxGeometry(bw, bh, bd), lambert(c));
  add(box(w - 0.2, H - 0.25, d - 0.2, 0x94543c), x, (H - 0.25) / 2, z);        // brick plinth
  add(box(w, 0.25, d, 0x8f8d84), x, H - 0.125, z);                              // concrete slab on top
  add(box(w + 0.1, 0.06, 0.1, 0x5f5d56), x, H - 0.28, z - d / 2 + 0.02);        // dark seam under the slab edge
  for (const dz of [-1, 1]) for (const dx of [-0.8, 0.4]) add(box(0.5, 0.35, 0.05, 0x743c2b), x + dx, 0.9, z + dz * (d / 2 - 0.08)); // darker bricks showing
  const collider = new THREE.Box3(new THREE.Vector3(x - w / 2, 0, z - d / 2), new THREE.Vector3(x + w / 2, H, z + d / 2));
  collider.noClimb = true; // Space ledge-climbing (#260) never grabs this one: it stays a two-person climb
  return { group: g, collider, height: H };
}
