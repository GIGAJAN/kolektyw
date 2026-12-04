// Can your torch's light get out? Cheap check with the same colliders the lamps use (stealth.js):
// cast a few rays from your head, weighted towards where the torch points, and count how many
// travel far (or leave through a door / window hole) without hitting a wall.
// A wardrobe, a shut room or a cellar lets almost nothing out; outdoors everything does.
import * as THREE from 'three';
import { TORCH_LEAK } from '../data/stealth.js';
import { paneFactor } from './glass.js';

const _ray = new THREE.Ray();
const _o = new THREE.Vector3();
const _hit = new THREE.Vector3();
const _aim = new THREE.Vector3();
const _end = new THREE.Vector3();

// Ray directions (unit, horizontal angle + elevation) are built once.
const DIRS = [];
for (let i = 0; i < TORCH_LEAK.ring; i++) {
  const a = (i / TORCH_LEAK.ring) * Math.PI * 2, e = TORCH_LEAK.ringTilt;
  DIRS.push(new THREE.Vector3(Math.sin(a) * Math.cos(e), Math.sin(e), Math.cos(a) * Math.cos(e)));
}
for (let i = 0; i < TORCH_LEAK.up; i++) {
  const a = (i / TORCH_LEAK.up) * Math.PI * 2, e = TORCH_LEAK.upTilt;
  DIRS.push(new THREE.Vector3(Math.sin(a) * Math.cos(e), Math.sin(e), Math.cos(a) * Math.cos(e)));
}

// A fan of rays in front of the torch (built from `aim` each time): the beam is where the light really goes.
const FAN = TORCH_LEAK.fan.map(() => new THREE.Vector3());
const _y = new THREE.Vector3(0, 1, 0);

// 0..1: the weighted share of rays that get out. `aim` is where the torch points (or null).
export function openShare(origin, aim, boxes) {
  if (!boxes?.length) return 1;
  _o.copy(origin);
  let open = 0, total = 0;
  const n = DIRS.length + (aim ? FAN.length : 0);
  for (let i = 0; i < n; i++) {
    let dir, w = 1;
    if (i < DIRS.length) dir = DIRS[i];
    else { dir = FAN[i - DIRS.length]; dir.copy(aim).applyAxisAngle(_y, TORCH_LEAK.fan[i - DIRS.length]); w = TORCH_LEAK.fanWeight; }
    total += w;
    _ray.set(_o, dir);
    let near = Infinity, glass = 1;
    _end.copy(dir).multiplyScalar(TORCH_LEAK.far).add(_o);
    for (const b of boxes) {
      if (b.containsPoint(_o)) continue; // the box you stand in (a doorway, a thin edge) is not a wall in the way
      if (_ray.intersectBox(b, _hit)) {
        const d = _hit.distanceTo(_o);
        if (d < TORCH_LEAK.far && b.panes) { const g = paneFactor(_o, _end, b); if (g > 0) { glass *= g; continue; } }   // through a window: the light gets out
        if (d < near) near = d;
      }
    }
    if (near >= TORCH_LEAK.far) open += w * glass;
  }
  return open / total;
}

const smooth = (x) => { x = Math.max(0, Math.min(1, x)); return x * x * (3 - 2 * x); };
// 0..1: how much of your torch's give-away shows outside. Closed = leak, open = 1.
export const torchExposure = (share) => TORCH_LEAK.leak + (1 - TORCH_LEAK.leak) * smooth(share / TORCH_LEAK.fullAt);
