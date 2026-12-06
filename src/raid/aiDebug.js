// ?debug only: what the guards' thinking costs, and which level each guard is on.
//   - a small text "AI: 0.31 ms  max 1.20" (smoothed, plus the worst frame of the last second) in the corner;
//   - a small coloured block over each guard: red = FULL, yellow = SAVING, green = RAILS, blue = ASLEEP
//     (colours: data/aiLevels.js markerColors, from the moodboard palette);
//   - console lines starting with "[AI]": the computed limits and the obstacle-grid self-check.
import * as THREE from 'three';
import { AI_LEVELS } from '../data/aiLevels.js';
import { selfCheck, box3Bounds } from './obstacleGrid.js';
import { segHitsBox } from './navObstacles.js';

export function createAiDebug({ scene, posts, bottom = 6 }) {
  const COLORS = [AI_LEVELS.markerColors.full, AI_LEVELS.markerColors.saving, AI_LEVELS.markerColors.rails, AI_LEVELS.markerColors.asleep];
  const geo = new THREE.BoxGeometry(0.3, 0.3, 0.3);
  const markers = new Map();
  const extras = new Map();
  for (const p of posts) {
    const m = new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ color: COLORS[0], depthTest: false, fog: false }));
    m.renderOrder = 999;
    m.frustumCulled = false;
    m.userData.level = 0;
    scene.add(m);
    markers.set(p, m);
  }

  const label = document.createElement('div');
  label.style.cssText = `position:fixed;left:6px;bottom:${bottom}px;z-index:50;font:11px monospace;color:#e8dfc8;background:rgba(20,22,15,0.7);padding:2px 5px;pointer-events:none`;
  document.body.appendChild(label);

  let t0 = 0, smooth = 0, frameMs = 0, shown = 0;
  const recent = [];   // [time, ms] over the last second
  const api = {
    /** Call before the guards (and the worker) are updated, and end() after. */
    begin() { t0 = performance.now(); },
    end() {
      const now = performance.now();
      frameMs = now - t0;
      smooth += (frameMs - smooth) * 0.05;
      recent.push([now, frameMs]);
      while (recent.length && now - recent[0][0] > 1000) recent.shift();
      if (now - shown > 250) {
        shown = now;
        const max = recent.reduce((m, r) => Math.max(m, r[1]), 0);
        const counts = [0, 0, 0, 0];
        for (const p of posts) counts[p.aiLevel] = (counts[p.aiLevel] ?? 0) + 1;
        label.textContent = `AI: ${smooth.toFixed(2)} ms  max ${max.toFixed(2)}   F${counts[0]} S${counts[1]} R${counts[2]} Z${counts[3]}`;
      }
      api.last = { smooth, frameMs, max: recent.reduce((m, r) => Math.max(m, r[1]), 0) };
    },
    last: { smooth: 0, frameMs: 0, max: 0 },
    mark(p, level) {
      const m = markers.get(p);
      m.position.set(p.guard.position.x, p.guard.position.y + 2.7, p.guard.position.z);
      if (m.userData.level !== level) { m.userData.level = level; m.material.color.setHex(COLORS[level]); }
    },
    /** The same coloured block over something that is not a guard (a dog, a signalman, the worker): created on first use. */
    markAt(key, pos, height, level) {
      let m = extras.get(key);
      if (!m) {
        m = new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ color: COLORS[level], depthTest: false, fog: false }));
        m.renderOrder = 999; m.frustumCulled = false; m.userData.level = level;
        scene.add(m); extras.set(key, m);
      }
      m.position.set(pos.x, pos.y + height, pos.z);
      if (m.userData.level !== level) { m.userData.level = level; m.material.color.setHex(COLORS[level]); }
    },
    log(text) { console.log(`[AI] ${text}`); },
    /** The grids must give the same answers as looping over every box: random rays, count the boxes the grid missed. */
    checkGrids({ sightGrid, blockerGrid }) {
      for (const [name, grid, bounds] of [['sight boxes', sightGrid, (b) => b], ['crates', blockerGrid, box3Bounds]]) {
        if (!grid) continue;
        const rects = grid.items.map(bounds);
        const area = { x0: Math.min(...rects.map((r) => r.x0)) - 20, z0: Math.min(...rects.map((r) => r.z0)) - 20, x1: Math.max(...rects.map((r) => r.x1)) + 20, z1: Math.max(...rects.map((r) => r.z1)) + 20 };
        const r = selfCheck(grid, { rays: 4000, area, hitsBox: (a, b, box) => segHitsBox(a, b, box, 0.05), bounds });
        api.log(`obstacle grid self-check (${name}, ${grid.items.length} boxes, 4000 random rays): mismatches = ${r.missed}`);
      }
    },
  };
  return api;
}
