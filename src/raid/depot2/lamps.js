// Lamps without real lights (#311): a pole, a glowing lamp head and a soft pool of light on the ground.
// Real lights stay for the moon and your flashlight only, because each shadowed light draws the scene again.
import * as THREE from 'three';
import { unitBox } from './kit.js';
import { BUILD_COLORS as C } from '../../data/depot2.js';

const glowMat = new THREE.MeshBasicMaterial({ color: 0xffb86a });                                   // sodium lamp (moodboard)
const poolMat = new THREE.MeshBasicMaterial({ color: 0xffb86a, transparent: true, opacity: 0.16, depthWrite: false });
const poolGeo = new THREE.CircleGeometry(1, 16).rotateX(-Math.PI / 2);

/** list: [{ x, z, y }] y = height of the ground or platform under the pole (default 0). */
export function addLamps(zone, list, { height = 4.2, pool = 3.2 } = {}) {
  const heads = [], pools = [];
  for (const l of list) {
    const y = l.y ?? 0;
    zone.box(l.x - 0.07, l.x + 0.07, y, y + height, l.z - 0.07, l.z + 0.07, C.steel, false, false);
    zone.box(l.x - 0.25, l.x + 0.25, y + height, y + height + 0.1, l.z - 0.25, l.z + 0.25, C.steel, false, false);
    heads.push({ x: l.x, y: y + height - 0.05, z: l.z, sx: 0.3, sy: 0.12, sz: 0.3 });
    pools.push({ x: l.x, y: y + 0.03, z: l.z, sx: pool, sy: 1, sz: pool });
  }
  const mk = (geo, m, items) => {
    const im = new THREE.InstancedMesh(geo, m, items.length);
    const m4 = new THREE.Matrix4(), q = new THREE.Quaternion(), p = new THREE.Vector3(), s = new THREE.Vector3();
    items.forEach((o, i) => im.setMatrixAt(i, m4.compose(p.set(o.x, o.y, o.z), q, s.set(o.sx, o.sy, o.sz))));
    im.computeBoundingSphere();
    im.userData.noMerge = true;
    zone.group.add(im);
  };
  if (heads.length) { mk(unitBox, glowMat, heads); mk(poolGeo, poolMat, pools); }
}
