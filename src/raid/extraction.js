// Extraction: the way out of a raid and back to the cellar.
// A green glowing ring on the floor. Walk into it and you're out.
// If EXTRACTION.seconds is above 0, a countdown runs first instead, and
// walking out of the ring cancels it.
// walkIn: false = only a marker (glow + sign); leaving is done some other way,
// e.g. pressing E at the car.
import * as THREE from 'three';
import { EXTRACTION } from '../data/extraction.js';

export function createExtraction({ position, onExtract, walkIn = true }) {
  const g = new THREE.Group();
  g.position.copy(position);
  const green = 0x7dff6a;

  const ring = new THREE.Mesh(
    new THREE.RingGeometry(EXTRACTION.radius - 0.12, EXTRACTION.radius, 48),
    new THREE.MeshBasicMaterial({ color: green, transparent: true, opacity: 0.7, side: THREE.DoubleSide, depthWrite: false })
  );
  ring.rotation.x = -Math.PI / 2;
  ring.position.y = 0.02;
  g.add(ring);

  // A soft column of light so you can spot the exit from across the room.
  const column = new THREE.Mesh(
    new THREE.CylinderGeometry(EXTRACTION.radius, EXTRACTION.radius, 3, 32, 1, true),
    new THREE.MeshBasicMaterial({
      color: green, transparent: true, opacity: 0.08, side: THREE.DoubleSide,
      depthWrite: false, blending: THREE.AdditiveBlending, alphaMap: fadeUpTexture(),
    })
  );
  column.position.y = 1.5;
  g.add(column);

  const light = new THREE.PointLight(green, 6, 6, 2);
  light.position.y = 0.6;
  g.add(light);

  const sign = textSprite('WYJŚCIE');
  sign.position.y = 2.4;
  g.add(sign);

  const ui = createCountdownUI();
  let timer = null; // null = not counting; otherwise seconds left
  let time = 0;
  const cancel = () => { timer = null; ui.hide(); };

  return {
    object: g,
    // playerPos: where the player is standing.
    update(dt, playerPos) {
      time += dt;
      ring.material.opacity = 0.45 + 0.3 * Math.sin(time * 3);
      if (!walkIn) return;
      const dx = playerPos.x - position.x, dz = playerPos.z - position.z;
      const inside = Math.hypot(dx, dz) < EXTRACTION.radius;
      if (timer === null && inside) {
        if (EXTRACTION.seconds <= 0) return onExtract(); // no waiting: straight out
        timer = EXTRACTION.seconds;
      }
      if (timer !== null && !inside) cancel();
      if (timer === null) return;
      timer -= dt;
      ui.show(timer, 1 - timer / EXTRACTION.seconds);
      if (timer <= 0) {
        cancel();
        onExtract();
      }
    },
    cancel,
  };
}

// Bottom-of-screen box: "EWAKUACJA 2.3 s" with a filling bar.
function createCountdownUI() {
  const box = document.createElement('div');
  box.style.cssText = 'position:fixed;left:50%;bottom:60px;transform:translateX(-50%);display:none;' +
    'color:#bfffb0;font:bold 16px monospace;text-align:center;text-shadow:0 0 6px #000;pointer-events:none;';
  box.innerHTML = '<div></div><div style="width:240px;height:6px;margin-top:6px;background:rgba(0,0,0,.5);border:1px solid #6c6">' +
    '<div style="height:100%;width:0;background:#7dff6a"></div></div>';
  document.body.appendChild(box);
  const label = box.firstChild, bar = box.lastChild.firstChild;
  return {
    show(secondsLeft, progress) {
      box.style.display = 'block';
      label.textContent = `EWAKUACJA… ${Math.max(0, secondsLeft).toFixed(1)} s`;
      bar.style.width = `${Math.min(100, progress * 100)}%`;
    },
    hide() { box.style.display = 'none'; },
  };
}

// Vertical gradient: solid at the bottom, fading out at the top.
function fadeUpTexture() {
  const c = document.createElement('canvas');
  c.width = 4; c.height = 64;
  const g = c.getContext('2d');
  const grad = g.createLinearGradient(0, 0, 0, 64);
  grad.addColorStop(0, '#000');
  grad.addColorStop(1, '#fff');
  g.fillStyle = grad;
  g.fillRect(0, 0, 4, 64);
  return new THREE.CanvasTexture(c);
}

function textSprite(text) {
  const c = document.createElement('canvas');
  c.width = 256; c.height = 64;
  const g = c.getContext('2d');
  g.font = 'bold 40px monospace';
  g.textAlign = 'center';
  g.textBaseline = 'middle';
  g.shadowColor = '#000'; g.shadowBlur = 8;
  g.fillStyle = '#b8ffa8';
  g.fillText(text, 128, 32);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: tex, depthWrite: false, transparent: true }));
  s.scale.set(1.6, 0.4, 1);
  return s;
}
