// Lets you click on a 3D object (like the cellar door or the exit marker).
// A drag to look around is not counted as a click. While the mouse is over
// the object the cursor becomes a hand and a small label shows what it does.
import * as THREE from 'three';

const raycaster = new THREE.Raycaster();
const pointer = new THREE.Vector2();
let label;

function showLabel(text, x, y) {
  if (!label) {
    label = document.createElement('div');
    label.style.cssText = 'position:fixed;pointer-events:none;color:#e8dfc8;font:13px monospace;' +
      'background:rgba(0,0,0,.6);padding:3px 7px;border-radius:3px;display:none;';
    document.body.appendChild(label);
  }
  label.textContent = text;
  label.style.left = `${x + 14}px`;
  label.style.top = `${y + 10}px`;
  label.style.display = text ? 'block' : 'none';
}

export function makeClickable(dom, camera, object, { isActive, onClick, text }) {
  const hits = (e) => {
    pointer.set((e.clientX / innerWidth) * 2 - 1, -(e.clientY / innerHeight) * 2 + 1);
    raycaster.setFromCamera(pointer, camera);
    return raycaster.intersectObject(object, true).length > 0;
  };
  let down = null, hovering = false;
  dom.addEventListener('pointerdown', (e) => { down = [e.clientX, e.clientY]; });
  dom.addEventListener('pointerup', (e) => {
    if (!isActive() || !down) return;
    const moved = Math.hypot(e.clientX - down[0], e.clientY - down[1]);
    if (moved < 5 && hits(e)) onClick();
  });
  dom.addEventListener('pointermove', (e) => {
    if (!isActive()) return;
    const now = hits(e);
    if (now) showLabel(typeof text === 'function' ? text() : text, e.clientX, e.clientY);
    else if (hovering) showLabel('', 0, 0);
    if (now !== hovering) dom.style.cursor = now ? 'pointer' : '';
    hovering = now;
  });
}

export function hideClickLabel() {
  if (label) label.style.display = 'none';
}
