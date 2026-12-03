// ?debug&acoustics: draws the feeler rays (coloured by what they hit, dark grey = open air)
// and a small readout of the room's numbers in the bottom-left corner. Used for tuning.
import * as THREE from 'three';
import { ACOUSTIC_MATERIALS, ACOUSTICS } from '../../data/acoustics.js';
import { MAT_NAMES, OPEN } from './materials.js';

export const ACOUSTICS_DEBUG = (() => {
  const q = new URLSearchParams(location.search);
  return q.has('debug') && q.has('acoustics');
})();

// Debug menu: the view is only built at start-up, so the toggle reloads the page with / without the flags.
export function toggleAcousticsDebug() {
  const q = new URLSearchParams(location.search);
  if (ACOUSTICS_DEBUG) q.delete('acoustics'); else { q.set('debug', ''); q.set('acoustics', ''); }
  location.search = q.toString().replace(/=(&|$)/g, '$1');
}

const OPEN_DRAW = 6; // metres: open rays are drawn this long, so the sky doesn't fill the screen

export function createDebugView(probe) {
  const n = probe.n;
  const pos = new Float32Array(n * 6), col = new Float32Array(n * 6);
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  geo.setAttribute('color', new THREE.BufferAttribute(col, 3));
  const lines = new THREE.LineSegments(geo, new THREE.LineBasicMaterial({ vertexColors: true, transparent: true, opacity: 0.8, depthWrite: false }));
  lines.frustumCulled = false;
  lines.raycast = () => {}; // never in the way of aiming at a cable
  lines.userData.acoustic = 'none';
  const colours = MAT_NAMES.map((name) => new THREE.Color(ACOUSTIC_MATERIALS[name].debug));

  const box = document.createElement('div');
  box.style.cssText = 'position:fixed;left:8px;bottom:8px;z-index:50;padding:6px 8px;background:rgba(38,34,27,.85);color:#e8dfc8;font:11px/1.35 monospace;white-space:pre;pointer-events:none;';
  document.body.appendChild(box);
  let textTimer = 0;

  // stats: { space, cache, occluded, total, irBuilds, irAge, ms }
  function update(scene, dt, stats) {
    if (scene && lines.parent !== scene) scene.add(lines);
    for (let i = 0; i < n; i++) {
      const k = i * 3, d = probe.dist[i];
      const len = d >= 0 ? d : OPEN_DRAW;
      pos[k * 2] = probe.from[k]; pos[k * 2 + 1] = probe.from[k + 1] - 0.15; pos[k * 2 + 2] = probe.from[k + 2]; // a little below the eye, so you can see them
      pos[k * 2 + 3] = probe.from[k] + probe.dirs[k] * len;
      pos[k * 2 + 4] = probe.from[k + 1] + probe.dirs[k + 1] * len;
      pos[k * 2 + 5] = probe.from[k + 2] + probe.dirs[k + 2] * len;
      const c = colours[d >= 0 && probe.mat[i] >= 0 ? probe.mat[i] : OPEN];
      col[k * 2] = col[k * 2 + 3] = c.r; col[k * 2 + 1] = col[k * 2 + 4] = c.g; col[k * 2 + 2] = col[k * 2 + 5] = c.b;
    }
    geo.attributes.position.needsUpdate = true;
    geo.attributes.color.needsUpdate = true;

    textTimer -= dt;
    if (textTimer > 0) return;
    textTimer = 0.25;
    const s = stats.space;
    const top = [...s.matArea].map((a, m) => [a, MAT_NAMES[m]]).filter(([a]) => a > 0.03).sort((a, b) => b[0] - a[0]).slice(0, 4)
      .map(([a, name]) => `${name} ${Math.round(a * 100)}%`).join(', ');
    const f = (v, d = 2) => (Number.isFinite(v) ? v.toFixed(d) : '-');
    box.textContent = [
      'ACOUSTICS',
      `enclosure ${Math.round(s.enclosure * 100)}%   outdoor ${Math.round(s.outdoor * 100)}%`,
      `volume ${Math.round(s.volume)} m³   area ${Math.round(s.area)} m²   mfp ${f(s.mfp, 1)} m`,
      `RT60 low ${f(s.rt60[0])}  mid ${f(s.rt60[1])}  high ${f(s.rt60[2])} s`,
      `absorb ${f(s.absorb[0])} / ${f(s.absorb[1])} / ${f(s.absorb[2])}`,
      `reflections ${s.refl.count}${s.slap.on ? `   slap-back ${f(s.slap.d, 0)} m` : ''}`,
      `surfaces: ${top || '-'}`,
      `occluded sources ${stats.occluded} / ${stats.total}`,
      `cache ${stats.cache ? `${stats.cache.entries.length} objects` : 'building...'}   echo rebuilt ${stats.irBuilds}× (${f(stats.irAge, 1)} s ago)`,
      `cost ${f(stats.ms, 3)} ms/frame (budget ${ACOUSTICS.probe.msPerFrame})`,
    ].join('\n');
  }
  return { update };
}
