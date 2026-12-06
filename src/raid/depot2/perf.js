// Debug counter for the new depot (#311): frames per second, draw calls and triangles per frame, shown only with ?debug.
// The renderer isn't handed to places, so the scene's onAfterRender hook gives us the renderer after each frame
// (the numbers include the shadow passes).
import * as THREE from 'three';
import { DEBUG } from '../../debug.js';

export function createPerf(scene) {
  if (!DEBUG) return { update() {}, stats: () => ({}) };
  const el = document.createElement('div');
  el.style.cssText = 'position:fixed;left:8px;bottom:8px;z-index:20;padding:4px 8px;font:12px monospace;color:#e8dfc8;' +
    'background:rgba(20,18,15,.7);border:1px solid #6b604c;border-radius:3px;pointer-events:none;display:none;';
  document.body.appendChild(el);
  let frames = 0, last = performance.now(), fps = 0, calls = 0, tris = 0, hooked = false;
  // The scene calls this at the end of each of its renders; the renderer's own counters are final by then.
  scene.onAfterRender = (renderer) => { calls = renderer.info.render.calls; tris = renderer.info.render.triangles; frames++; hooked = true; };
  return {
    update() {
      const now = performance.now();
      el.style.display = 'block';
      if (now - last >= 500) {
        fps = frames * 1000 / (now - last); frames = 0; last = now;
        el.textContent = `fps ${fps.toFixed(0)}  draws ${calls}  tris ${(tris / 1000).toFixed(0)}k`;
      }
    },
    stats: () => ({ fps, calls, tris, hooked }),
    hide() { el.style.display = 'none'; },
  };
}
