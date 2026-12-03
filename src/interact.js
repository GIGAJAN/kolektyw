// "Look at something and press E": when the crosshair points at an object
// that's close enough, a prompt like "[F] Wyjdź na wyprawę" appears, and
// pressing E uses it. Works the same with the mouse grabbed or in drag mode.
import * as THREE from 'three';
import { CONTROLS } from './data/controls.js';

const raycaster = new THREE.Raycaster();
const CENTER = new THREE.Vector2(0, 0);
let prompt;

export function showPrompt(text) { // shared: one prompt line for every "[F] …" (vaults.js uses it too)
  if (!prompt) {
    prompt = document.createElement('div');
    prompt.style.cssText = 'position:fixed;left:50%;top:calc(50% + 28px);transform:translateX(-50%);' +
      'color:#efe6cc;font:bold 14px monospace;text-shadow:0 0 5px #000;pointer-events:none;display:none;';
    document.body.appendChild(prompt);
  }
  prompt.textContent = text;
  prompt.style.display = text ? 'block' : 'none';
}

export function createInteraction(camera, object, { text, onUse, maxDistance = 2.2 }) {
  let aimed = false;
  window.addEventListener('keydown', (e) => {
    if (e.code === CONTROLS.use.code && aimed && !e.repeat) onUse();
  });
  return {
    // Call every frame while this place is active.
    update() {
      raycaster.setFromCamera(CENTER, camera);
      raycaster.far = maxDistance;
      const now = raycaster.intersectObject(object, true).length > 0;
      if (now !== aimed) showPrompt(now ? `[${CONTROLS.use.label}] ${text}` : '');
      aimed = now;
    },
    // Call when leaving this place, so the prompt doesn't stay on screen.
    reset() {
      if (aimed) showPrompt(''); // only clear the prompt if it was this one's (several share it)
      aimed = false;
    },
  };
}
