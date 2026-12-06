// Kaban's PS1 look: a hand-made low-poly model (about 2700 triangles, one 256 px texture
// with baked shading) laid over the box guard from guardModel.js.
//
// The box guard still does all the work: the AI, the walk cycle, the torch and its beam,
// the baton, the revolver, the glass and the papirosa. This file only swaps what you SEE
// of his body: it hides the box meshes and hangs six rigid pieces of the model on the same
// groups the animation already moves (body, legs, arms, head). Nothing else changes.
//
// The model is in assets/models/kaban_ps1.glb. Each piece is already in its group's own
// frame (the pivot at the hip, shoulder or head centre; the torch arm's resting angle and
// the forward tilt of the head taken out), so it can be added with no offset.
//
// If the file cannot be loaded, the guard simply stays the box guard.

import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';

// Which guard variants get the PS1 model. Only Kaban has one so far.
export const PS1_SKIN_VARIANTS = ['kaban'];

const MODEL_URL = new URL('../../assets/models/kaban_ps1.glb', import.meta.url).href;
const PIECES = ['body', 'legL', 'legR', 'armL', 'armR', 'head'];

// Loaded once, before the first guard is built: createGuard() is synchronous, so the
// module waits here (top-level await) and every guard after that can be skinned at once.
let pieces = null;
let material = null;
try {
  const gltf = await new GLTFLoader().loadAsync(MODEL_URL);
  const found = {};
  gltf.scene.traverse((o) => {
    if (!o.isMesh) return;
    const name = o.name.replace(/^kaban_/, '');
    if (PIECES.includes(name)) found[name] = o.geometry;
    if (!material && o.material.map) {
      const map = o.material.map;
      // Hard texels, no blur: the PS1 look. The retro pass (src/ui/retroPass.js) does the rest.
      map.magFilter = THREE.NearestFilter;
      map.minFilter = THREE.NearestFilter;
      map.generateMipmaps = false;
      map.needsUpdate = true;
      // Lambert like every other guard material, so the night lighting treats him the same.
      // The shading (darker armpits, collar, belly fold) is baked into the texture itself.
      material = new THREE.MeshLambertMaterial({ map });
    }
  });
  if (PIECES.every((n) => found[n]) && material) pieces = found;
  else console.warn('[guardSkinPs1] kaban_ps1.glb is missing pieces, using the box guard');
} catch (err) {
  console.warn('[guardSkinPs1] could not load kaban_ps1.glb, using the box guard', err);
}

/**
 * Lays the PS1 model over a guard made by createGuard(). Returns false (and changes
 * nothing) when the model is not loaded.
 */
export function applyPs1Skin(guard) {
  if (!pieces) return false;
  const p = guard.userData.parts;

  // Things he holds or switches on and off stay exactly as the box guard builds them.
  const keep = new Set();
  for (const key of ['torch', 'baton', 'glass', 'revolver', 'hipCuffs']) p[key]?.traverse((o) => keep.add(o));
  guard.userData.smoke?.cig?.traverse((o) => keep.add(o));

  // Hide the box body (not remove: other code may still hold on to these meshes).
  const hidden = [];
  p.body.traverse((o) => { if (o.isMesh && o.visible && !keep.has(o)) { o.visible = false; hidden.push(o); } });

  const groups = { body: p.body, legL: p.legL, legR: p.legR, armL: p.armL, armR: p.armR, head: p.headPivot };
  const added = [];
  for (const name of PIECES) {
    const mesh = new THREE.Mesh(pieces[name], material);   // geometry shared by every Kaban
    mesh.name = `ps1_${name}`;
    groups[name].add(mesh);
    added.push(mesh);
  }
  guard.userData.ps1Skin = { hidden, added };
  return true;
}

/** Takes the PS1 model off again and shows the box guard (the side-by-side tool page uses it). */
export function removePs1Skin(guard) {
  const skin = guard.userData.ps1Skin;
  if (!skin) return;
  for (const m of skin.added) m.removeFromParent();
  for (const m of skin.hidden) m.visible = true;
  guard.userData.ps1Skin = null;
}
