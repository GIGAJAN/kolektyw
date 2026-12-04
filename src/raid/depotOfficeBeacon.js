// The alarm's loudspeaker horn and orange-red flasher on the office's front wall, left of the door
// (the sodium lamp is on the right). Dark until the alarm rings; then the flasher sweeps round and its glow
// sweeps over the wall. No real light: a bright core, a pulsing halo and an additive patch on the wall
// (every real light would slow every shader in the depot).
import * as THREE from 'three';
import { OFFICE as O } from '../data/depotOffice.js';
import { OFFICE_ALARM as A } from '../data/officeAlarm.js';
import { COL, put, cylinder, canvasTex } from './depotOfficeParts.js';
import { LV } from './depotOfficeShell.js';

const HZ = O.D / 2;
const BX = -1.9, BY = LV.C1 + 0.7;        // the flasher, mirrored from the lamp on the other side of the sign
const HX_ = -2.75;                         // the horn

let glowTex = null;
const glowTexture = () => (glowTex ??= canvasTex(64, 64, (g) => {
  const grad = g.createRadialGradient(32, 32, 1, 32, 32, 31);
  grad.addColorStop(0, 'rgba(255,255,255,1)'); grad.addColorStop(0.4, 'rgba(255,255,255,0.45)'); grad.addColorStop(1, 'rgba(255,255,255,0)');
  g.fillStyle = grad; g.fillRect(0, 0, 64, 64);
}));

export function buildBeacon(ctx) {
  const g = ctx.group;
  // the horn: a grey loudspeaker cone on a bracket, pointing out over the yard
  put(g, COL.steel, 0.14, 0.2, 0.04, HX_, BY, HZ + 0.02);
  const horn = cylinder(g, COL.concreteDark, 0.2, 0.06, 0.4, HX_, BY, HZ + 0.26, 10);
  horn.rotation.x = -Math.PI / 2;
  const hornAt = new THREE.Object3D();      // the siren sound comes from here
  hornAt.position.set(HX_, BY, HZ + 0.5);
  g.add(hornAt);
  // the flasher: a steel base on the wall and a glass-orange cap
  put(g, COL.steel, 0.26, 0.26, 0.04, BX, BY, HZ + 0.02);
  put(g, COL.steel, 0.2, 0.08, 0.2, BX, BY - 0.1, HZ + 0.15);

  const live = new THREE.Group();            // it moves and changes: kept out of the merge
  live.userData.noMerge = true;
  g.add(live);
  const glass = new THREE.MeshBasicMaterial({ color: 0x3a1d14, transparent: true, opacity: 0.8 });
  const cap = new THREE.Mesh(new THREE.BoxGeometry(0.2, 0.22, 0.2), glass);
  cap.position.set(BX, BY + 0.06, HZ + 0.15);
  live.add(cap);
  const core = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.16, 0.14), new THREE.MeshBasicMaterial({ color: 0xff8a3c }));   // the sweeping bar inside
  const spin = new THREE.Group();
  spin.position.copy(cap.position);
  spin.add(core);
  live.add(spin);
  const additive = (color, opacity) => new THREE.SpriteMaterial({ map: glowTexture(), color, transparent: true, opacity, blending: THREE.AdditiveBlending, depthWrite: false });
  const halo = new THREE.Sprite(additive(0xff8a3c, 0));
  halo.position.set(BX, BY + 0.06, HZ + 0.4);
  live.add(halo);
  const washMat = new THREE.MeshBasicMaterial({
    map: glowTexture(), color: 0xd9583b, transparent: true, opacity: 0, blending: THREE.AdditiveBlending, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2,
  });
  const wash = new THREE.Mesh(new THREE.PlaneGeometry(4.4, 3.2), washMat);
  wash.position.set(BX, BY - 0.2, HZ + 0.05);
  wash.userData.glow = true;
  live.add(wash);

  let angle = 0, pulse = 0;
  ctx.beacon = {
    hornAt,
    /** Call every frame: on = the alarm is ringing. */
    update(dt, on) {
      pulse += ((on ? 1 : 0) - pulse) * Math.min(1, dt * 12);
      if (pulse < 0.01 && !on) { halo.visible = wash.visible = spin.visible = false; glass.color.setHex(0x3a1d14); return; }
      halo.visible = wash.visible = spin.visible = true;
      angle += dt * A.beacon.spinHz * Math.PI * 2;
      spin.rotation.y = angle;
      const sweep = Math.max(0, Math.cos(angle)) ** 2;          // brightest when the bar points at you
      const beat = 0.55 + 0.45 * Math.abs(Math.sin(angle * A.beacon.pulseHz / A.beacon.spinHz * 0.5));
      glass.color.setHex(0xd9583b);
      halo.material.opacity = pulse * (0.35 + 0.65 * sweep);
      halo.scale.setScalar(A.beacon.halo * (0.7 + 0.3 * beat));
      washMat.opacity = pulse * A.beacon.wash * (0.25 + 0.75 * sweep);
      wash.position.x = BX + Math.sin(angle) * 0.9;              // the glow wanders over the bricks as it turns
    },
  };
}
