// Exit marker (#321): hold X and a small label floats over your vehicle (the raid's one live exit):
// a tiny drawn icon, "Wyjazd: <name> · 42 m". Always readable through walls, hidden when off-screen.
// HTML overlay projected from the 3D spot, in the same paper-coloured monospace as the other HUD labels.
import * as THREE from 'three';
import { state } from '../state.js';
import { VEHICLES } from '../data/vehicles.js';
import { CONTROLS } from '../data/controls.js';
import { EXIT_MARKER } from '../data/extraction.js';

// Tiny pictograms in the label colour (no emoji): bike = two wheels and a frame, car = body and two wheels.
const ICONS = {
  bicycle: '<circle cx="4" cy="11" r="3"/><circle cx="14" cy="11" r="3"/><path d="M4 11 8 5h4l2 6M8 5 10 11"/>',
  car: '<path d="M1 11V8l2-3h8l3 3v3z"/><circle cx="5" cy="11.5" r="1.8" fill="currentColor"/><circle cx="12" cy="11.5" r="1.8" fill="currentColor"/>',
};

export function createExitMarkers({ camera, target }) {
  const el = document.createElement('div');
  el.style.cssText = `position:fixed;left:0;top:0;display:none;pointer-events:none;color:${EXIT_MARKER.color};` +
    `font:${EXIT_MARKER.fontPx}px/1 monospace;text-shadow:0 0 6px #000,0 1px 2px #000;white-space:nowrap;z-index:5`;
  document.body.appendChild(el);
  let held = false;
  const down = (e) => { if (e.code === CONTROLS.markers.code) held = true; };
  const up = (e) => { if (e.code === CONTROLS.markers.code) held = false; };
  const blur = () => { held = false; };
  window.addEventListener('keydown', down);
  window.addEventListener('keyup', up);
  window.addEventListener('blur', blur);
  const p = new THREE.Vector3();
  let lastText = '';

  return {
    update() {
      if (!held) { el.style.display = 'none'; return; }
      target.getWorldPosition(p);
      const dist = Math.round(camera.position.distanceTo(p));
      p.y += EXIT_MARKER.height;
      p.project(camera); // z > 1: behind the camera
      if (p.z > 1 || Math.abs(p.x) > 1 || Math.abs(p.y) > 1) { el.style.display = 'none'; return; }
      const id = VEHICLES[state.vehicle] ? state.vehicle : 'lada';
      const text = `Wyjazd: ${VEHICLES[id].name} · ${dist} m`;
      if (text !== lastText) {
        lastText = text;
        const icon = id === 'bicycle' ? ICONS.bicycle : ICONS.car;
        el.innerHTML = `<svg width="18" height="16" viewBox="0 0 18 16" fill="none" stroke="currentColor" stroke-width="1.4" style="vertical-align:middle;margin-right:5px">${icon}</svg>${text}`;
      }
      el.style.display = 'block';
      el.style.transform = `translate(${(p.x * 0.5 + 0.5) * innerWidth}px,${(-p.y * 0.5 + 0.5) * innerHeight}px) translate(-50%,-100%)`;
    },
    // The label only exists while the raid is on screen (raidLocation calls these on enter/leave).
    hide() { held = false; el.style.display = 'none'; },
  };
}
