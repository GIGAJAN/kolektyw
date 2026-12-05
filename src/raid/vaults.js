// Climbing through windows and over low fences (#150): look at one and press F (or Space, #260).
// You swing over in under a second (a little noisy), and land on the other side.
// A place hands over a list of { hit, box, text }: hit = what you aim at,
// box = the low thing you climb over (a window sill, a fence), text = the prompt.
// The list can change (a generated building is new every raid): call setItems().
import * as THREE from 'three';
import { CONTROLS } from '../data/controls.js';
import { PLAYER } from '../data/player.js';
import { showPrompt } from '../interact.js';

const ray = new THREE.Raycaster();
const CENTER = new THREE.Vector2(0, 0);
const _to = new THREE.Vector3();

export function createVaults({ camera, player, isPlaying }) {
  let items = [];
  let aimed = null;

  // Over the aimed sill / fence: F here, Space through the player (#260), so Space never also jumps.
  function vaultAimed() {
    if (!aimed || !isPlaying()) return false;
    const { box } = aimed;
    // Over the thin side of the box, to just past it, keeping your place along it.
    const alongX = box.max.x - box.min.x > box.max.z - box.min.z;
    const p = camera.position;
    _to.set(THREE.MathUtils.clamp(p.x, box.min.x + 0.3, box.max.x - 0.3), 0, THREE.MathUtils.clamp(p.z, box.min.z + 0.3, box.max.z - 0.3));
    const past = PLAYER.radius + 0.25;
    if (alongX) _to.z = p.z < (box.min.z + box.max.z) / 2 ? box.max.z + past : box.min.z - past;
    else _to.x = p.x < (box.min.x + box.max.x) / 2 ? box.max.x + past : box.min.x - past;
    if (!player.startVault?.(_to, box.max.y)) return false;
    setAim(null);
    return true;
  }
  window.addEventListener('keydown', (e) => { if (e.code === CONTROLS.use.code && !e.repeat) vaultAimed(); });
  player.addSpaceAction?.(vaultAimed);

  function setAim(next) {
    if (next === aimed) return;
    showPrompt(next ? `[${CONTROLS.use.label} / SPACJA] ${next.text}` : '');
    aimed = next;
  }

  return {
    setItems(list) { items = list ?? []; setAim(null); },
    // Every frame while you're in the place.
    update() {
      if (!isPlaying() || player.isClimbing?.() || player.isVaulting?.() || player.isProne?.() || !items.length) return setAim(null);
      ray.setFromCamera(CENTER, camera);
      ray.far = 1.6;
      const hits = ray.intersectObjects(items.map((i) => i.hit), false);
      setAim(hits.length ? items.find((i) => i.hit === hits[0].object) : null);
    },
    reset() { setAim(null); },
  };
}
