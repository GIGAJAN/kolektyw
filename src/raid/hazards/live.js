// Live wires and the fuse box of a generated building. Tunables: RAID.live in
// src/data/raid.js.
//  - Some cables (model.userData.live, set in generator/assemble.js) hum faintly
//    and spit a small spark now and then. E on one = shock (see pickup.js).
//  - The fuse box on a wall: E cuts the power. Every live cable becomes safe
//    (userData.safe), the lamps go out, and it is LOUD: a clunk, plus a
//    'raid:noise' event (kind 'breaker') for any danger that listens for noise.
import * as THREE from 'three';
import { RAID } from '../../data/raid.js';
import { attachSound, playBuffer, playUI, isAudioReady } from '../../audio/audio.js';
import { raidBuffer } from '../sounds/raidSounds.js';
import { CONTROLS } from '../../data/controls.js';

const L = RAID.live;
const between = ([a, b]) => a + Math.random() * (b - a);
const isLive = (m) => m.userData.live && !m.userData.safe;

export function createLive({ scene, camera, isPlaying }) {
  const ray = new THREE.Raycaster();
  ray.far = L.fuseRange;
  const centre = new THREE.Vector2(0, 0);
  const sparkMat = new THREE.MeshBasicMaterial({ color: 0xffe3a8 });
  const sparkGeo = new THREE.BoxGeometry(0.05, 0.05, 0.05);

  let built = null;
  let wires = [];      // { model, buzz, crackle, spark, wait, left }
  let powerOn = true;
  let aimed = false;

  // One label for the fuse box prompt and its messages (same look as other prompts).
  const label = document.createElement('div');
  label.style.cssText = 'position:fixed;left:0;right:0;top:calc(50% + 28px);text-align:center;display:none;' +
    'color:#ece6d4;font:bold 14px monospace;text-shadow:0 0 6px #000;pointer-events:none;';
  document.body.appendChild(label);
  let messageUntil = 0;
  const show = (text) => { label.textContent = text; label.style.display = text ? 'block' : 'none'; };

  window.addEventListener('keydown', (e) => {
    if (e.code !== CONTROLS.use.code || e.repeat || !aimed || !powerOn || !built || !isPlaying()) return;
    cutPower();
  });

  function cutPower() {
    powerOn = false;
    for (const w of wires) {
      w.model.userData.safe = true;
      w.buzz?.stop();
      w.spark.visible = false;
    }
    for (const l of built.lamps) l.base = 0; // lamps stay off (generatedLocation.update reads base)
    built.tubeMat.color.set(0x14160f);
    const lamp = built.fuseBox.userData.lamp;
    if (lamp) lamp.material = new THREE.MeshStandardMaterial({ color: 0x2b2d27, roughness: 1 });
    playUI(raidBuffer('breaker'), { volume: L.breakerVolume, scene });
    window.dispatchEvent(new CustomEvent('raid:noise', { detail: { kind: 'breaker', amount: L.breakerNoise } }));
    show('Prąd odcięty. Zrobiło się ciemno, a ten trzask było słychać wszędzie.');
    messageUntil = performance.now() + 3500;
    aimed = false;
  }

  function startWire(model) {
    const spark = new THREE.Mesh(sparkGeo, sparkMat);
    spark.visible = false;
    scene.add(spark);
    return { model, buzz: null, crackle: null, spark, wait: between(L.sparkEvery), left: 0 };
  }

  // Sound sources can only be made once the audio system is running.
  function addSounds(w) {
    const opts = { refDistance: L.buzzRefDistance, maxDistance: L.buzzMaxDistance };
    w.buzz = attachSound(w.model, scene, opts);
    w.crackle = attachSound(w.model, scene, opts);
    if (w.buzz) playBuffer(w.buzz, raidBuffer('buzz'), { loop: true, volume: L.buzzVolume });
  }

  function stopWire(w) {
    w.buzz?.stop();
    w.crackle?.stop();
    scene.remove(w.spark);
  }

  function findFuse() {
    ray.setFromCamera(centre, camera);
    const hit = ray.intersectObjects(scene.children, true).find((h) => !h.object.isSprite && h.object.material?.depthWrite !== false);
    let obj = hit?.object;
    while (obj && obj !== built.fuseBox) obj = obj.parent;
    return !!obj;
  }

  return {
    // built: what buildBuilding returned. pickups: the Set of cable models.
    start(b, pickups) {
      this.stop();
      built = b;
      powerOn = true;
      wires = [...pickups].filter((m) => m.userData.live).map(startWire);
    },
    update(dt) {
      if (!built) return;
      const now = performance.now();
      if (isAudioReady()) for (const w of wires) if (!w.buzz && powerOn) addSounds(w);
      for (const w of wires) {
        if (!powerOn || !w.model.parent) { // cut, or already picked up
          w.buzz?.stop();
          w.spark.visible = false;
          continue;
        }
        w.wait -= dt;
        if (w.wait <= 0) { // a spark at the cable end
          w.wait = between(L.sparkEvery);
          w.left = L.sparkSeconds;
          w.model.getWorldPosition(w.spark.position);
          w.spark.position.y += 0.12;
          w.spark.position.x += (Math.random() - 0.5) * 0.4;
          w.spark.position.z += (Math.random() - 0.5) * 0.4;
          playBuffer(w.crackle, raidBuffer('spark'), { volume: L.sparkVolume });
        }
        w.left -= dt;
        w.spark.visible = w.left > 0 && Math.sin(now * 0.12) > -0.3; // flickers while it lasts
      }
      // The fuse box prompt.
      if (!isPlaying() || !built.fuseBox) { aimed = false; if (now > messageUntil) show(''); return; }
      aimed = powerOn && findFuse();
      if (aimed) show(`[${CONTROLS.use.label}] Odetnij prąd (zrobi hałas)`);
      else if (now > messageUntil) show('');
    },
    stop() {
      for (const w of wires) stopWire(w);
      wires = [];
      built = null;
      aimed = false;
      show('');
    },
  };
}
