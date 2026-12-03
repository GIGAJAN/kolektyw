// A sodium street lamp (ДНаТ) on a bracket on the goods shed's gable: a cobra-head
// housing on a bent pipe, throwing a weak orange-yellow pool on the slabs below. Old
// ballast, tired tube: it hums and wavers, every so often it stutters, and now and then
// it drops out altogether and slowly warms back up from a dull pink to orange, the way
// these lamps do.
//
// Built at the wall's face: the bracket sticks out along +z, the light points down.
import * as THREE from 'three';
import { LAMP_TUNING as L } from '../data/depot.js';

const COL = { iron: 0x2b2d27, housing: 0x5f5d56, glass: 0xffb86a, warm: 0x8a4a35 };
const lambert = (c, extra = {}) => new THREE.MeshLambertMaterial({ color: c, flatShading: true, ...extra });
const at = (mesh, x, y, z) => { mesh.position.set(x, y, z); return mesh; };
const between = ([a, b]) => a + Math.random() * (b - a);

export function createSodiumLamp() {
  const group = new THREE.Group();
  // wall plate, a bent pipe arm, the cobra head
  group.add(at(new THREE.Mesh(new THREE.BoxGeometry(0.2, 0.3, 0.04), lambert(COL.iron)), 0, 0, 0.02));
  const arm = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.035, 1.3, 6), lambert(COL.iron));
  arm.rotation.x = Math.PI / 2 - 0.25;
  group.add(at(arm, 0, 0.15, 0.62));
  const head = new THREE.Group();
  head.position.set(0, 0.32, 1.3);
  head.rotation.x = -0.12;
  group.add(head);
  head.add(at(new THREE.Mesh(new THREE.BoxGeometry(0.32, 0.14, 0.62), lambert(COL.housing)), 0, 0, 0.05));
  head.add(at(new THREE.Mesh(new THREE.BoxGeometry(0.28, 0.05, 0.5), lambert(COL.iron)), 0, 0.09, 0.02));
  // the bowl underneath: glows with the tube
  const glassMat = new THREE.MeshLambertMaterial({ color: 0x3a3428, emissive: COL.glass, emissiveIntensity: 0 });
  const bowl = new THREE.Mesh(new THREE.BoxGeometry(0.24, 0.06, 0.44), glassMat);
  head.add(at(bowl, 0, -0.09, 0.06));

  // The light: a spot pointing down (one shadow map instead of a point light's six).
  const light = new THREE.SpotLight(COL.glass, 0, L.range, L.angle, 0.7, 1.6);
  light.position.set(0, 0.2, 1.36);
  light.castShadow = true;
  light.shadow.mapSize.set(512, 512);
  light.shadow.bias = -0.0008;
  light.shadow.normalBias = 0.03;
  light.shadow.camera.near = 0.3;
  group.add(light);
  const target = new THREE.Object3D();
  target.position.set(0, -6, 3.2);           // down, and a little out over the road
  group.add(target);
  light.target = target;

  // The flicker: a little state machine.
  //   on       - steady, a faint hum in the brightness; now and then a stutter or a drop-out
  //   stutter  - snapping on and off for a second or so
  //   off      - dead for a few seconds
  //   warmup   - back from a dull pink glow to full orange over several seconds
  let mode = 'on', t = 0, next = between(L.stutterEvery);
  const warm = new THREE.Color(COL.warm), full = new THREE.Color(COL.glass);
  let level = 1;                                  // 0..1, how lit the tube is
  const apply = (k, colourK = 1) => {
    light.intensity = L.intensity * k;
    light.color.copy(warm).lerp(full, colourK);
    glassMat.emissive.copy(light.color);
    glassMat.emissiveIntensity = 0.9 * k;
  };
  apply(1);

  return {
    group,
    light,
    update(dt) {
      t += dt;
      if (mode === 'on') {
        level = 0.93 + Math.sin(t * 31) * 0.03 + (Math.random() - 0.5) * 0.04;
        apply(level);
        if (t > next) {
          t = 0;
          mode = Math.random() < L.dropOutShare ? 'off' : 'stutter';
          next = mode === 'off' ? between(L.offFor) : between(L.stutterFor);
        }
      } else if (mode === 'stutter') {
        // snapping: mostly off, flashing on in short bursts
        apply(Math.sin(t * 47) + Math.sin(t * 13) > 0.6 ? 0.8 : 0.05);
        if (t > next) { t = 0; mode = 'on'; next = between(L.stutterEvery); }
      } else if (mode === 'off') {
        apply(0);
        if (t > next) { t = 0; mode = 'warmup'; next = L.warmupFor; }
      } else {
        const k = Math.min(1, t / next);
        apply(0.15 + 0.8 * k * k, k);
        if (t > next) { t = 0; mode = 'on'; next = between(L.stutterEvery); }
      }
    },
  };
}
