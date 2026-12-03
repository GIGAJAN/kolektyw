// First-person controls: click to grab the mouse, WASD to walk, Shift to run,
// C to crouch, Space to jump, mouse to look around, Esc to let go. Walls and
// big objects stop you; anything low enough you step or jump up onto.
// If the mouse can't be grabbed, you look around by dragging instead.
import * as THREE from 'three';
import { PointerLockControls } from 'three/addons/controls/PointerLockControls.js';
import { PLAYER } from '../data/player.js';
import { createPauseMenu } from '../ui/pauseMenu.js';
import { reportMovement, reportLanding } from './stealth.js';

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
  // Read live, so the settings screen (src/ui/settings.js) can change the sensitivity while playing.
  Object.defineProperty(controls, 'pointerSpeed', { get: () => PLAYER.mouseSensitivity, set() {} });
  camera.position.y = PLAYER.eyeHeight;

  const pressed = new Set();
  const isDown = (action) => KEYS[action].some((code) => pressed.has(code));
  // Standing on: the floor (0) or the top of a crate. feetY = where your feet are.
  let feetY = 0, vy = 0, grounded = true, crouch = false, eye = PLAYER.eyeHeight;
  window.addEventListener('keydown', (e) => {
    pressed.add(e.code);
    if (!isActive() || e.repeat) return;
    if (e.code === 'KeyC') crouch = !crouch; // toggle, so you can sneak for a long time
    if (e.code === 'Space') {
      e.preventDefault();
      if (grounded) { vy = PLAYER.jumpSpeed; grounded = false; crouch = false; }
    }
  });
  window.addEventListener('keyup', (e) => pressed.delete(e.code));
  window.addEventListener('blur', () => pressed.clear()); // don't keep walking after alt-tab

  const overlay = createPauseMenu(); // Wznów / Ustawienia / Menu główne (src/ui/pauseMenu.js)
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
    const running = moving && isDown('run') && !crouch;
    lastMove = { moving, running };
    if (moving) {
      const speed = crouch ? PLAYER.crouchSpeed : running ? PLAYER.runSpeed : PLAYER.walkSpeed;
      step.normalize().multiplyScalar(speed * dt);
      // Move along X and Z separately so you slide along walls instead of sticking.
      const reach = grounded ? PLAYER.stepHeight : PLAYER.mantle; // mid-jump you can grab an edge and climb up
      tryMove(camera.position, step.x, 0, colliders, feetY, eye, reach);
      tryMove(camera.position, 0, step.z, colliders, feetY, eye, reach);
      bobTime += dt * (crouch ? 6 : running ? 12 : 9);
    }

    // Up and down: jumping, falling off a crate, stepping up onto something low.
    const ground = groundUnder(camera.position.x, camera.position.z, feetY, colliders, grounded ? PLAYER.stepHeight : PLAYER.mantle);
    if (!grounded || feetY > ground + 0.001) {
      vy -= PLAYER.gravity * dt;
      feetY += vy * dt;
      if (feetY <= ground) {
        if (vy < -3) reportLanding(); // a real drop, not a little step
        feetY = ground; vy = 0; grounded = true;
      } else grounded = false;
    } else {
      feetY = ground; // walked up onto something low
    }

    // Crouching eases you down and back up; a gentle head bob while walking.
    eye += ((crouch ? PLAYER.crouchEyeHeight : PLAYER.eyeHeight) - eye) * Math.min(1, dt * PLAYER.crouchEase);
    const targetBob = moving && grounded ? Math.sin(bobTime) * PLAYER.bobAmount * (crouch ? 0.5 : 1) : 0;
    bob += (targetBob - bob) * Math.min(1, dt * 12);
    camera.position.y = feetY + eye + bob;
    reportMovement({ moving, running, crouch, dt });
  }

  // A new place: back on the floor, standing up.
  function resetVertical() {
    feetY = 0; vy = 0; grounded = true; crouch = false; eye = PLAYER.eyeHeight;
  }

  // True while the player is in the game (not on the pause screen).
  const isActive = () => controls.isLocked || dragMode;

  return {
    update,
    controls,
    isActive,
    resetVertical,
    isCrouching: () => crouch,
    // Where your body is and what it's doing (src/raid/playerBody.js draws it).
    pose: () => ({ feetY, eye, crouch, grounded, vy, moving: lastMove.moving, running: lastMove.running, walk: bobTime }),
    isMoving: () => isActive() && lastMove.moving,
    isRunning: () => isActive() && lastMove.running,
  };
}

// Something blocks you if it's in your way between your knees and your eyes:
// lower than a step you walk up onto, higher than your eyes you pass under (door lintels).
function isBlocked(x, z, colliders, feetY, eye, reach = PLAYER.stepHeight) {
  const r = PLAYER.radius;
  return colliders.some(
    (box) =>
      box.min.y < feetY + eye && box.max.y > feetY + reach &&
      x + r > box.min.x && x - r < box.max.x && z + r > box.min.z && z - r < box.max.z
  );
}

// The highest top you could be standing on here (0 = the floor).
function groundUnder(x, z, feetY, colliders, reach = PLAYER.stepHeight) {
  const r = PLAYER.radius * 0.6; // most of your feet must be on it
  let ground = 0;
  for (const box of colliders) {
    if (box.max.y > feetY + reach || box.max.y <= ground) continue;
    if (x + r > box.min.x && x - r < box.max.x && z + r > box.min.z && z - r < box.max.z) ground = box.max.y;
  }
  return ground;
}

function tryMove(position, dx, dz, colliders, feetY, eye, reach) {
  if (!isBlocked(position.x + dx, position.z + dz, colliders, feetY, eye, reach)) {
    position.x += dx;
    position.z += dz;
  }
}

function createCrosshair() {
  const el = document.createElement('div');
  el.style.cssText = `
    position: fixed; left: 50%; top: 50%; width: 4px; height: 4px; margin: -2px 0 0 -2px;
    border-radius: 50%; background: rgba(230, 225, 210, 0.8); pointer-events: none; display: none;`;
  document.body.appendChild(el);
  return el;
}
