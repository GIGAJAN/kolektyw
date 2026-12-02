// First-person controls: click to grab the mouse, WASD to walk, Shift to run,
// mouse to look around, Esc to let go. Walls and big objects stop you.
// If the mouse can't be grabbed, you look around by dragging instead.
import * as THREE from 'three';
import { PointerLockControls } from 'three/addons/controls/PointerLockControls.js';
import { PLAYER } from '../data/player.js';

const KEYS = {
  forward: ['KeyW', 'ArrowUp'],
  back: ['KeyS', 'ArrowDown'],
  left: ['KeyA', 'ArrowLeft'],
  right: ['KeyD', 'ArrowRight'],
  run: ['ShiftLeft', 'ShiftRight'],
};

// colliders: a list of THREE.Box3 the player can't walk into.
export function createPlayerControls(camera, colliders) {
  const controls = new PointerLockControls(camera, document.body);
  controls.pointerSpeed = PLAYER.mouseSensitivity;
  camera.position.y = PLAYER.eyeHeight;

  const pressed = new Set();
  const isDown = (action) => KEYS[action].some((code) => pressed.has(code));
  window.addEventListener('keydown', (e) => pressed.add(e.code));
  window.addEventListener('keyup', (e) => pressed.delete(e.code));
  window.addEventListener('blur', () => pressed.clear()); // don't keep walking after alt-tab

  const overlay = createPauseOverlay();
  const crosshair = createCrosshair();
  const hint = document.getElementById('hint');
  const lockedHint = hint?.textContent ?? '';
  const show = (playing) => {
    overlay.style.display = playing ? 'none' : 'flex';
    crosshair.style.display = playing ? 'block' : 'none';
    if (!playing) pressed.clear();
  };

  // Some places (embedded previews, some browsers) refuse to grab the mouse.
  // Then we fall back to "drag mode": hold the mouse button and drag to look.
  let dragMode = false;
  const startDragMode = () => {
    if (controls.isLocked || dragMode) return;
    dragMode = true;
    if (hint) hint.textContent = 'WASD – chodzenie · przeciągnij myszą – rozglądanie · Esc – pauza';
    show(true);
  };
  const stopDragMode = () => {
    dragMode = false;
    if (hint) hint.textContent = lockedHint;
    show(false);
  };

  // Three.js prints a red console error when the grab is refused; we handle it
  // ourselves, so switch that off to keep the console clean for testing.
  document.removeEventListener('pointerlockerror', controls._onPointerlockError);
  document.addEventListener('pointerlockerror', startDragMode);
  overlay.addEventListener('click', () => {
    try {
      // Ask directly (not controls.lock()) so a refusal can be caught quietly.
      document.body.requestPointerLock()?.catch?.(startDragMode);
    } catch {
      startDragMode();
    }
    setTimeout(() => { if (!controls.isLocked) startDragMode(); }, 300);
  });
  controls.addEventListener('lock', () => { dragMode = false; show(true); });
  controls.addEventListener('unlock', () => show(false));
  window.addEventListener('keydown', (e) => { if (e.code === 'Escape' && dragMode) stopDragMode(); });

  const look = new THREE.Euler(0, 0, 0, 'YXZ');
  let dragging = false;
  window.addEventListener('mousedown', () => { dragging = dragMode; });
  window.addEventListener('mouseup', () => { dragging = false; });
  window.addEventListener('mousemove', (e) => {
    if (!dragging) return;
    look.setFromQuaternion(camera.quaternion);
    look.y -= e.movementX * 0.004 * PLAYER.mouseSensitivity;
    look.x -= e.movementY * 0.004 * PLAYER.mouseSensitivity;
    look.x = Math.max(-1.5, Math.min(1.5, look.x)); // don't flip upside down
    camera.quaternion.setFromEuler(look);
  });

  const forward = new THREE.Vector3();
  const side = new THREE.Vector3();
  const step = new THREE.Vector3();
  let bobTime = 0;
  let bob = 0;

  // How the player moved last frame; guards listen for this (standing still is silent).
  let lastMove = { moving: false, running: false };

  function update(dt) {
    if (!controls.isLocked && !dragMode) return;
    dt = Math.min(dt, 0.05); // after a lag spike, don't teleport through a wall

    const ahead = (isDown('forward') ? 1 : 0) - (isDown('back') ? 1 : 0);
    const strafe = (isDown('right') ? 1 : 0) - (isDown('left') ? 1 : 0);

    camera.getWorldDirection(forward);
    forward.y = 0;
    forward.normalize();
    side.crossVectors(forward, camera.up).normalize();
    step.set(0, 0, 0).addScaledVector(forward, ahead).addScaledVector(side, strafe);

    const moving = step.lengthSq() > 0;
    lastMove = { moving, running: moving && isDown('run') };
    if (moving) {
      const running = isDown('run');
      step.normalize().multiplyScalar((running ? PLAYER.runSpeed : PLAYER.walkSpeed) * dt);
      // Move along X and Z separately so you slide along walls instead of sticking.
      tryMove(camera.position, step.x, 0, colliders);
      tryMove(camera.position, 0, step.z, colliders);
      bobTime += dt * (running ? 12 : 9);
    }

    // Gentle head bob that eases back to still when you stop.
    const targetBob = moving ? Math.sin(bobTime) * PLAYER.bobAmount : 0;
    bob += (targetBob - bob) * Math.min(1, dt * 12);
    camera.position.y = PLAYER.eyeHeight + bob;
  }

  // True while the player is in the game (not on the pause screen).
  const isActive = () => controls.isLocked || dragMode;

  return {
    update,
    controls,
    isActive,
    isMoving: () => isActive() && lastMove.moving,
    isRunning: () => isActive() && lastMove.running,
  };
}

function isBlocked(x, z, colliders) {
  const r = PLAYER.radius;
  return colliders.some(
    (box) =>
      box.min.y < PLAYER.eyeHeight && // things above your head (like a door lintel) don't block
      x + r > box.min.x && x - r < box.max.x && z + r > box.min.z && z - r < box.max.z
  );
}

function tryMove(position, dx, dz, colliders) {
  if (!isBlocked(position.x + dx, position.z + dz, colliders)) {
    position.x += dx;
    position.z += dz;
  }
}

function createPauseOverlay() {
  const el = document.createElement('div');
  el.style.cssText = `
    position: fixed; inset: 0; display: flex; flex-direction: column;
    align-items: center; justify-content: center; gap: 10px; cursor: pointer;
    background: rgba(10, 10, 8, 0.55); color: #ddd6c4; font: 15px/1.5 monospace;
    text-align: center; user-select: none;`;
  el.innerHTML = `
    <div style="font-size: 22px; font-weight: bold; letter-spacing: 2px;">KLIKNIJ, ŻEBY GRAĆ</div>
    <div>W A S D – chodzenie · Shift – bieg<br>mysz – rozglądanie · Esc – pauza<br>E – podnieś / użyj · F – sprawdź kabel</div>`;
  document.body.appendChild(el);
  return el;
}

function createCrosshair() {
  const el = document.createElement('div');
  el.style.cssText = `
    position: fixed; left: 50%; top: 50%; width: 4px; height: 4px; margin: -2px 0 0 -2px;
    border-radius: 50%; background: rgba(230, 225, 210, 0.8); pointer-events: none; display: none;`;
  document.body.appendChild(el);
  return el;
}
