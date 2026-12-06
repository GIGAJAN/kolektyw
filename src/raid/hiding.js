// Hiding spots (#152): a wardrobe, a steel locker, an empty wagon. Look at one
// and press F to get in: you stand still inside and peek out through a crack.
// Guards and soldiers walk past (stealth.js currentHidden = 1, you're almost
// invisible), but breathing hard still gives you away, and a dog can smell you.
// F again (or any walking key) and you step out, with a small creak.
// A spot is { hit, inside, out, text, look }: hit = what you aim at,
// inside / out = world points (eyes inside, feet outside), look: 'slats' | 'crack'.
import * as THREE from 'three';
import { CONTROLS } from '../data/controls.js';
import { showPrompt } from '../interact.js';
import { playUI } from '../audio/audio.js';
import { raidBuffer } from './sounds/raidSounds.js';

const ray = new THREE.Raycaster();
const CENTER = new THREE.Vector2(0, 0);

export function createHiding({ camera, player, isPlaying }) {
  let spots = [];
  let aimed = null;
  const overlay = createOverlay();

  function setAim(next) {
    if (next === aimed) return;
    showPrompt(next ? `[${CONTROLS.use.label}] ${next.text}` : '');
    aimed = next;
  }

  function getIn(spot) {
    if (!player.hideIn?.(spot, () => { overlay.show(null); creak(0.25); })) return;
    overlay.show(spot.look ?? 'slats');
    creak(0.35);
    setAim(null);
  }
  const creak = (volume) => playUI(raidBuffer('doorCreak'), { volume, rate: 1.3 });

  window.addEventListener('keydown', (e) => {
    if (e.code !== CONTROLS.use.code || e.repeat || !isPlaying()) return;
    if (player.isHiding?.()) { player.leaveHide(); return; }
    if (aimed) getIn(aimed);
  });

  return {
    setItems(list) { spots = list ?? []; setAim(null); },
    // Every frame while you're in the place.
    update() {
      if (!isPlaying() || player.isHiding?.() || player.isClimbing?.() || player.isVaulting?.() || !spots.length) return setAim(null);
      ray.setFromCamera(CENTER, camera);
      ray.far = 1.8;
      // A spot with a .front (the office wardrobes) opens from that side only, not through the wall behind it.
      const open = spots.filter((s) => !s.front || (camera.position.x - s.inside.x) * s.front.x + (camera.position.z - s.inside.z) * s.front.z > 0);
      const hits = ray.intersectObjects(open.map((s) => s.hit), false);
      setAim(hits.length ? open.find((s) => s.hit === hits[0].object) : null);
    },
    reset() {
      setAim(null);
      if (player.isHiding?.()) player.leaveHide();
      overlay.show(null);
    },
  };
}

// The view from inside: dark, with light only through the vent slats (a locker,
// a wardrobe) or the gap of a sliding door left ajar (a wagon).
function createOverlay() {
  const el = document.createElement('div');
  el.style.cssText = 'position:fixed;inset:0;z-index:8;pointer-events:none;display:none;';
  document.body.appendChild(el);
  const looks = {
    // Horizontal slits across the middle of the screen.
    slats: 'background:linear-gradient(#0b0c0a 0 38%, transparent 38% 41%, #0b0c0a 41% 46%, transparent 46% 49%, #0b0c0a 49% 54%, transparent 54% 57%, #0b0c0a 57% 100%);',
    // One tall gap in the middle.
    crack: 'background:linear-gradient(90deg, #0b0c0a 0 43%, transparent 43% 57%, #0b0c0a 57% 100%);',
  };
  const label = document.createElement('div');
  label.style.cssText = 'position:absolute;left:50%;bottom:90px;transform:translateX(-50%);font:bold 12px monospace;color:#e8dfc8;opacity:.75;letter-spacing:1px;text-shadow:0 0 4px #000';
  label.textContent = `W KRYJÓWCE · ${CONTROLS.use.label} – wyjdź`;
  return {
    show(look) {
      el.style.display = look ? 'block' : 'none';
      if (!look) return;
      el.style.cssText = `position:fixed;inset:0;z-index:8;pointer-events:none;display:block;${looks[look] ?? looks.slats}`;
      el.appendChild(label);
    },
  };
}
