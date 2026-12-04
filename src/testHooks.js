// Test handles for Claude's browser checks, only with ?debug in the address.
// Before this, every task pasted temporary "window.__player = ..." lines into main.js and had
// to remember to delete them before committing. Now they are always here, under window.__z:
//   __z.camera, __z.player, __z.colliders, __z.views (views.active = current place id), __z.places, __z.THREE
//   await __z.key('KeyW', 800)   hold a key for 800 ms (dispatched on window only: on document too fires twice)
//   await __z.sleep(500)         wait; the preview runs at a low frame rate, so wait generously
//   await __z.reload(['/src/raid/depot.js'])  refetch changed modules past the cache, then reload the page
import * as THREE from 'three';
import { DEBUG } from './debug.js';

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

export function exposeTestHooks(handles) {
  if (!DEBUG) return;
  window.__z = {
    THREE,
    ...handles,
    sleep,
    async key(code, holdMs = 100) {
      window.dispatchEvent(new KeyboardEvent('keydown', { code, key: code, bubbles: true }));
      await sleep(holdMs);
      window.dispatchEvent(new KeyboardEvent('keyup', { code, key: code, bubbles: true }));
    },
    async reload(files = []) {
      for (const f of files) await fetch(f, { cache: 'reload' });
      location.reload();
    },
  };
}
