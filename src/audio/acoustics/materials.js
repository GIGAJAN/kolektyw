// What a mesh is made of, acoustically. The contract (docs/ACOUSTICS.md):
//   mesh.userData.acoustic = 'brick'                          one object (its children inherit it)
//   scene.userData.acoustics = { default, ground, outdoor }   a whole place
// Also read: material.userData.acoustic (survives mergeStatic, which keeps the material
// but drops the mesh), and 'none' on a mesh = sound ignores it.
// Untagged: the place's default, else a cheap guess from the material's name/colour, else concrete.
import { ACOUSTIC_MATERIALS } from '../../data/acoustics.js';

// Flat lookup tables, indexed by a small material id (fast inside the ray loops).
export const MAT_NAMES = Object.keys(ACOUSTIC_MATERIALS);
export const MAT_ID = Object.fromEntries(MAT_NAMES.map((n, i) => [n, i]));
export const MAT_ABS = new Float32Array(MAT_NAMES.length * 3);
export const MAT_TL = new Float32Array(MAT_NAMES.length);
MAT_NAMES.forEach((n, i) => {
  const m = ACOUSTIC_MATERIALS[n];
  for (let b = 0; b < 3; b++) MAT_ABS[i * 3 + b] = m.absorb[b];
  MAT_TL[i] = m.tl;
});
export const OPEN = MAT_ID.open;
export const CONCRETE = MAT_ID.concrete;
export const IGNORE = -1;

const idOf = (name) => (typeof name === 'string' && name in MAT_ID ? MAT_ID[name] : null);

// The place's settings, with safe fallbacks.
export function sceneAcoustics(scene) {
  const a = scene?.userData?.acoustics ?? {};
  return {
    def: idOf(a.default),
    ground: idOf(a.ground),
    outdoor: typeof a.outdoor === 'boolean' ? a.outdoor : null,
  };
}

// Name keywords (Polish and English, since both appear in the code) -> material.
const WORDS = [
  [/glass|szk|window|okno|szyb/i, 'glass'], [/brick|ceg/i, 'brick'], [/tile|kafel|płytk/i, 'tile'],
  [/metal|steel|iron|stal|blach|rail|szyn|pipe|rur|wagon|tank/i, 'metal'], [/wood|drew|desk|plank|board|deska/i, 'wood'],
  [/fabric|carpet|dywan|curtain|zasł|mattress|matera|sofa|kanap|cloth/i, 'fabric'], [/grass|traw/i, 'grass'],
  [/leaf|leaves|foliage|tree|drzew|bush|krzak|liś/i, 'foliage'], [/gravel|żwir|ballast|tłucz/i, 'gravel'],
  [/sand|piach|piasek/i, 'sand'], [/water|woda|puddle|kału/i, 'water'], [/soil|dirt|ziemi|błot|mud/i, 'soil'],
  [/plaster|tynk/i, 'plaster'], [/concrete|beton/i, 'concrete'],
];

// A guess from what the thing looks like. Cheap: runs once per mesh when a place is cached.
function guess(mesh, mat) {
  const text = `${mesh.name ?? ''} ${mat?.name ?? ''}`;
  if (text.trim()) for (const [re, name] of WORDS) if (re.test(text)) return MAT_ID[name];
  if (!mat) return null;
  if (mat.metalness !== undefined && mat.metalness > 0.5) return MAT_ID.metal;
  if (mat.transparent && mat.opacity < 0.95) return MAT_ID.glass;
  const c = mat.color;
  if (!c) return null;
  const max = Math.max(c.r, c.g, c.b), min = Math.min(c.r, c.g, c.b);
  const sat = max > 0 ? (max - min) / max : 0;
  if (sat < 0.18) return null; // greys: let the default (concrete) have it
  if (c.g >= c.r && c.g > c.b) return max < 0.35 ? MAT_ID.foliage : MAT_ID.grass;
  if (c.r > c.g && c.g > c.b) { // reds and browns
    if (c.r > 0.45 && c.g < c.r * 0.55) return MAT_ID.brick;
    return max < 0.3 ? MAT_ID.soil : MAT_ID.wood;
  }
  return null;
}

// Material id for a mesh: tag on it or its nearest tagged ancestor, tag on its material,
// the place default, a guess, or concrete. IGNORE (-1) for 'none'.
// isGround: a big flat slab at the bottom (the place's ground material wins for those).
export function resolveMaterial(mesh, scene, place, isGround) {
  for (let o = mesh; o && o !== scene; o = o.parent) {
    const tag = o.userData?.acoustic;
    if (tag === 'none') return IGNORE;
    const id = idOf(tag);
    if (id !== null) return id;
  }
  const mat = Array.isArray(mesh.material) ? mesh.material[0] : mesh.material;
  if (mat?.userData?.acoustic === 'none') return IGNORE;
  const own = idOf(mat?.userData?.acoustic);
  if (own !== null) return own;
  if (isGround && place.ground !== null) return place.ground;
  if (place.def !== null) return place.def;
  return guess(mesh, mat) ?? CONCRETE;
}
