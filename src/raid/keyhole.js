// Peeking through a keyhole (#263): crouched at a shut door, hold F and the view jumps to the far side of the door,
// seen through a dark keyhole-shaped frame. Your real camera never moves (guards and the net read it), so the
// view is a second camera (`peekView.camera`, which views.js and the torch use while it is set).
import * as THREE from 'three';
import { DOORS } from '../data/stealth.js';
import { CONTROLS } from '../data/controls.js';

/** views.js draws with `peekView.camera ?? camera`. */
export const peekView = { camera: null };

const euler = new THREE.Euler(0, 0, 0, 'YXZ');
const wrap = (a) => Math.atan2(Math.sin(a), Math.cos(a));

// Dark concrete frame (#2b2d27) with a keyhole cut out: round top, tapered slot. Scales with the shorter screen side.
function createOverlay() {
  const el = document.createElement('div');
  el.style.cssText = 'position:fixed;inset:0;z-index:8;pointer-events:none;display:none;';
  el.innerHTML = `<svg width="100%" height="100%" viewBox="-50 -50 100 100" preserveAspectRatio="xMidYMid meet" style="overflow:visible">
    <path fill="#2b2d27" fill-rule="evenodd" d="M-4000 -4000H4000V4000H-4000Z M-5 -8.2L-10 23L10 23L5 -8.2A11 11 0 1 0 -5 -8.2Z"/></svg>
    <div style="position:absolute;left:50%;bottom:90px;transform:translateX(-50%);font:bold 12px monospace;color:#e8dfc8;opacity:.75;letter-spacing:1px;text-shadow:0 0 4px #000">ZERKASZ PRZEZ DZIURKĘ · puść ${CONTROLS.use.label} – wróć</div>`;
  document.body.appendChild(el);
  return { show: (on) => { el.style.display = on ? 'block' : 'none'; } };
}

export function createKeyhole({ camera, player }) {
  const overlay = createOverlay();
  const cam = new THREE.PerspectiveCamera();
  cam.userData.peek = true;   // the torch shines from here, not from the hand (flashlight.js)
  let state = null;           // { door, yaw, quat }

  function end() {
    if (!state) return;
    camera.quaternion.copy(state.quat);   // back to looking exactly where you were
    state = null;
    peekView.camera = null;
    player.setPeeking?.(false);
    overlay.show(false);
  }

  return {
    get active() { return !!state; },
    get door() { return state?.door ?? null; },
    /** dir: world {x, z}, from the player's side of the door towards the far side. */
    begin(door, dir) {
      if (state) return;
      state = { door, quat: camera.quaternion.clone(), yaw: Math.atan2(-dir.x, -dir.z) };
      player.setPeeking?.(true);
      // (at your own crouched eye height, ~1.05 m, about where a lock is: right on any floor, upstairs too)
      cam.position.set(door.at.x + dir.x * DOORS.peekDepth, camera.position.y, door.at.z + dir.z * DOORS.peekDepth);
      camera.quaternion.setFromEuler(euler.set(0, state.yaw, 0));   // straight through the door
      cam.quaternion.copy(camera.quaternion);   // (right away, not only from the next update: the very first frame looks the right way)
      peekView.camera = cam;
      overlay.show(true);
    },
    end,
    /** Every frame: a little looking around (the real camera turns, clamped), mirrored on the keyhole camera. */
    update() {
      if (!state) return;
      const lim = THREE.MathUtils.degToRad(DOORS.peekLook);
      euler.setFromQuaternion(camera.quaternion, 'YXZ');
      euler.set(THREE.MathUtils.clamp(euler.x, -lim, lim), state.yaw + THREE.MathUtils.clamp(wrap(euler.y - state.yaw), -lim, lim), 0);
      camera.quaternion.setFromEuler(euler);
      cam.quaternion.copy(camera.quaternion);
      cam.fov = camera.fov; cam.aspect = camera.aspect; cam.near = camera.near; cam.far = camera.far;
      cam.updateProjectionMatrix();
    },
  };
}
