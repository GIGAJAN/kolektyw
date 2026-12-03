// Rain (short streaks) or snow (slow flakes) in a box around the camera, and a quiet rain loop.
// One LineSegments and one Points, made once; the drops are wrapped round the camera instead of
// being created and destroyed, so it costs next to nothing. Only for outdoor places (sky.js opts.outdoor).
import * as THREE from 'three';
import { SKY } from '../data/sky.js';
import { playUI, makeBuffer, noise } from '../audio/audio.js';

// Keep v inside [c - size/2, c + size/2) by wrapping round.
const wrapAround = (v, c, size) => c + ((((v - c + size / 2) % size) + size) % size) - size / 2;

// A hush of rain on a roof: band-passed noise with the odd tick. Short loop with soft ends.
function rainBuffer() {
  const len = 2.2;
  let a = 0, b = 0;
  return makeBuffer(len, (t) => {
    const n = noise();
    a += 0.5 * (n - a);
    b += 0.04 * (n - b);
    const tick = Math.random() < 0.0015 ? noise() * 0.5 : 0;
    return ((a - b) * 0.9 + tick) * 0.7 * Math.min(1, t / 0.04, (len - t) / 0.04);
  });
}

function createRainSound(scene) {
  let src = null, level = 0, buf = null;
  return function set(amount) {
    const lv = amount < 0.05 ? 0 : amount < 0.5 ? 1 : 2;
    if (lv === level) return;
    try { src?.stop(); } catch { /* already stopped */ }
    src = null;
    level = lv;
    if (!lv) return;
    buf = buf ?? rainBuffer();
    src = playUI(buf, { volume: SKY.rainSound * (lv === 1 ? 0.55 : 1), scene, wet: 0 });
    if (src) src.loop = true;
    else level = -1; // audio not running yet: try again next time
  };
}

export function createPrecip(scene, camera) {
  const B = SKY.box, H = SKY.height;
  const make = (n) => {
    const p = new Float32Array(n * 3);
    for (let i = 0; i < n; i++) p.set([(Math.random() - 0.5) * B, Math.random() * H - 4, (Math.random() - 0.5) * B], i * 3);
    return p;
  };

  // Rain: two vertices per drop (head and tail), one line each.
  const rainPos = make(SKY.rainDrops), rainLines = new Float32Array(SKY.rainDrops * 6);
  const rainGeo = new THREE.BufferGeometry();
  rainGeo.setAttribute('position', new THREE.BufferAttribute(rainLines, 3));
  const rainMat = new THREE.LineBasicMaterial({ color: 0x9aa4ab, transparent: true, opacity: 0.3, fog: false, depthWrite: false });
  const rain = new THREE.LineSegments(rainGeo, rainMat);

  // Snow: one point per flake.
  const snowPos = make(SKY.snowFlakes), snowOut = new Float32Array(SKY.snowFlakes * 3);
  const snowGeo = new THREE.BufferGeometry();
  snowGeo.setAttribute('position', new THREE.BufferAttribute(snowOut, 3));
  const snowMat = new THREE.PointsMaterial({ color: 0xd7dde8, size: 2, sizeAttenuation: false, transparent: true, opacity: 0.8, fog: false, depthWrite: false });
  const snow = new THREE.Points(snowGeo, snowMat);

  for (const o of [rain, snow]) { o.frustumCulled = false; o.visible = false; o.raycast = () => {}; scene.add(o); }
  const rainSound = createRainSound(scene);
  let t = 0;

  return {
    update(dt, w, daylight = 0) {
      if (!w) return;
      t += dt;
      const flakes = w.snow ? w.rain : 0, drops = w.snow ? 0 : w.rain;
      rainSound(drops > 0 ? drops : flakes * 0.5);
      const c = camera.position;
      const slant = w.wind * 3; // the wind pushes it sideways

      rain.visible = drops > 0.02;
      if (rain.visible) {
        const n = Math.ceil(SKY.rainDrops * drops);
        rainMat.opacity = 0.22 + 0.13 * daylight;
        const k = SKY.streak / SKY.rainSpeed;
        for (let i = 0; i < n; i++) {
          const j = i * 3;
          rainPos[j] = wrapAround(rainPos[j] + slant * dt, c.x, B);
          rainPos[j + 1] = c.y - 4 + ((((rainPos[j + 1] - SKY.rainSpeed * dt - (c.y - 4)) % H) + H) % H);
          rainPos[j + 2] = wrapAround(rainPos[j + 2], c.z, B);
          const o = i * 6;
          rainLines[o] = rainPos[j]; rainLines[o + 1] = rainPos[j + 1]; rainLines[o + 2] = rainPos[j + 2];
          rainLines[o + 3] = rainPos[j] - slant * k; rainLines[o + 4] = rainPos[j + 1] + SKY.streak; rainLines[o + 5] = rainPos[j + 2];
        }
        rainGeo.setDrawRange(0, n * 2);
        rainGeo.attributes.position.needsUpdate = true;
      }

      snow.visible = flakes > 0.02;
      if (snow.visible) {
        const n = Math.ceil(SKY.snowFlakes * flakes);
        for (let i = 0; i < n; i++) {
          const j = i * 3;
          snowPos[j] = wrapAround(snowPos[j] + (slant * 0.5 + Math.sin(t * 0.8 + i) * 0.4) * dt, c.x, B);
          snowPos[j + 1] = c.y - 4 + ((((snowPos[j + 1] - SKY.snowSpeed * dt - (c.y - 4)) % H) + H) % H);
          snowPos[j + 2] = wrapAround(snowPos[j + 2] + Math.cos(t * 0.6 + i * 1.7) * 0.3 * dt, c.z, B);
          snowOut[j] = snowPos[j]; snowOut[j + 1] = snowPos[j + 1]; snowOut[j + 2] = snowPos[j + 2];
        }
        snowGeo.setDrawRange(0, n);
        snowGeo.attributes.position.needsUpdate = true;
      }
    },
  };
}
