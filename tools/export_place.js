// Exports ONE place of the JS game for the Godot port (see docs/GODOT_PORTING.md, "Jak przeniesc kolejne miejsce").
//   <place>.glb         the look: every visible mesh with its materials and canvas textures embedded
//   <place>.place.json  what is not a mesh: colliders, lights, spawn, fog, tone mapping, background, sky colours
// The Godot tool godot/tools/bake_place.gd turns both into godot/scenes/places/<place>.tscn.
// Open tools/export_place.html?place=cellar in a browser, or run: node tools/godot-export/run_export.mjs cellar
// The courtyard also writes elevator_site.glb (the space elevator build site, every stage in one file, one node per part)
// and the "stageColliders" list in its json; courtyard.glb itself does not contain the site.
// &post=<url> uploads the files (POST <url>?name=<file>) instead of downloading them, for a scripted run.
import * as THREE from 'three';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';

// One entry per place: builds it exactly as the game does and returns the view ({ scene, colliders, spawn, ... }).
// Adding a place = one line here (its create...View function and the arguments the game passes).
const PLACES = {
  cellar: async () => {
    const { createCellarView } = await import('../src/cellar/cellarScene.js');
    const camera = new THREE.PerspectiveCamera(75, 16 / 9, 0.05, 400);
    return createCellarView(camera, { onDoor() {}, isPlaying: () => true, locations: [], goTo() {}, calls: {} });
  },
  courtyard: async () => {
    const { createCourtyard } = await import('../src/cellar/courtyard.js');
    const camera = new THREE.PerspectiveCamera(75, 16 / 9, 0.05, 450);
    return createCourtyard(camera, { goTo() {}, isPlaying: () => true });
  },
  // The test room = the boiler house alone (src/testRoom/boilerRoom.js), lit and fogged like the raid location in src/raid/testBuildingLocation.js (no side rooms, no yard).
  testroom: async () => {
    const { createBoilerRoom } = await import('../src/testRoom/boilerRoom.js');
    const { TORCH_TONE } = await import('../src/data/flashlight.js');
    const room = createBoilerRoom();
    const scene = new THREE.Scene();
    scene.background = new THREE.Color(0x2b2d27);
    scene.fog = new THREE.Fog(0x2b2d27, 7, 26);
    scene.add(room);
    return { scene, colliders: room.userData.colliders, spawn: { position: new THREE.Vector3(-0.5, 0, 5.5), lookAt: new THREE.Vector3(-1.6, 1.8, -2.5) }, toneMapping: THREE.ACESFilmicToneMapping, exposure: TORCH_TONE.exposure };
  },
};

const THREE_TONEMAP = { [THREE.NoToneMapping]: 'none', [THREE.LinearToneMapping]: 'linear', [THREE.ReinhardToneMapping]: 'reinhard', [THREE.ACESFilmicToneMapping]: 'aces' };
const r4 = (n) => Math.round(n * 10000) / 10000;
const vec = (v) => [r4(v.x), r4(v.y), r4(v.z)];
const hex = (c) => '#' + c.getHexString(); // sRGB hex, the same notation the moodboard palette uses
const log = (s) => { document.getElementById('log').textContent += s + '\n'; console.log(s); };

// ---------- JSON: everything that is not a mesh ----------
function collectLights(scene) {
  const lights = [], ambient = [];
  const p = new THREE.Vector3(), t = new THREE.Vector3();
  scene.updateMatrixWorld(true);
  scene.traverse((o) => {
    if (!o.isLight) return;
    for (let a = o; a; a = a.parent) if (!a.visible) return; // a light that is off in the default state is left out
    if (o.isHemisphereLight || o.isAmbientLight) {
      ambient.push({ type: o.isHemisphereLight ? 'hemisphere' : 'ambient', color: hex(o.color), groundColor: o.groundColor ? hex(o.groundColor) : null, intensity: r4(o.intensity) });
      return;
    }
    const type = o.isDirectionalLight ? 'directional' : o.isSpotLight ? 'spot' : o.isPointLight ? 'point' : null;
    if (!type) return;
    o.getWorldPosition(p);
    const l = { type, name: o.name || null, position: vec(p), color: hex(o.color), intensity: r4(o.intensity), castShadow: !!o.castShadow };
    if (o.isPointLight || o.isSpotLight) { l.distance = o.distance; l.decay = o.decay; }
    if (o.isDirectionalLight || o.isSpotLight) { o.target.updateWorldMatrix(true, false); l.target = vec(o.target.getWorldPosition(t)); }
    if (o.isSpotLight) { l.angle = r4(o.angle); l.penumbra = r4(o.penumbra); }
    lights.push(l);
  });
  return { lights, ambient };
}

function skyColours(scene) {
  let sky = null;
  scene.traverse((o) => {
    const u = o.isMesh && o.material?.isShaderMaterial && o.material.uniforms;
    if (u?.uTop && u?.uHorizon) sky = { top: hex(u.uTop.value), horizon: hex(u.uHorizon.value) }; // src/world/sky.js dome
  });
  return sky;
}

// The build site (courtyard): which colliders stand at which stage. A box that is "switched off" sits at 1e6 (see elevatorSite.js).
function siteColliders(site) {
  const out = [], seen = new Set();
  for (let n = 0; n <= 6; n++) {
    site.setStage(n);
    for (const b of site.colliders) {
      if (seen.has(b) || b.min.x > 1e5) continue;
      seen.add(b);
      out.push({ from: n, center: vec(b.getCenter(new THREE.Vector3())), size: vec(b.getSize(new THREE.Vector3())) });
    }
  }
  return out;
}

function placeJson(id, view) {
  const { scene } = view;
  const { lights, ambient } = collectLights(scene);
  const fog = scene.fog ? (scene.fog.isFogExp2 ? { mode: 'exp2', color: hex(scene.fog.color), density: scene.fog.density } : { mode: 'linear', color: hex(scene.fog.color), near: scene.fog.near, far: scene.fog.far }) : null;
  return {
    place: id,
    worldMinutes: null, // filled in run()
    note: 'Generated by tools/export_place.js. Never hand-edit; re-run the export.',
    colliders: view.colliders.filter((b) => !view.site || !view.site.colliders.includes(b)).map((b) => ({ center: vec(b.getCenter(new THREE.Vector3())), size: vec(b.getSize(new THREE.Vector3())) })),
    lights, ambient,
    groundY: 0, // the JS walking code treats y = 0 as the ground everywhere; Godot needs a real floor collider
    spawn: { position: vec(view.spawn.position), lookAt: vec(view.spawn.lookAt) },
    fog,
    toneMapping: THREE_TONEMAP[view.toneMapping ?? THREE.NoToneMapping] ?? 'none',
    exposure: view.exposure ?? 1,
    background: scene.background?.isColor ? hex(scene.background) : null,
    sky: skyColours(scene),
    ceiling: view.ceiling ?? null,
    far: view.far ?? null,
  };
}

// ---------- glb: make the scene something glTF can say ----------
const swaps = new Map(); // original material -> glTF-ready material
const byKey = new Map(); // identical materials are written once (the game builds a fresh copy per prop)
const texByPixels = new Map(); // identical canvases (the same rusty steel painted again for every station) are written once
const normalOf = new Map();
let matCount = 0;

// A canvas painted twice gives equal pixels: reuse the first texture so the glb holds one PNG, not ten.
function sameTexture(t) {
  if (!t || !t.image || !t.image.toDataURL) return t;
  const key = [t.image.toDataURL(), t.wrapS, t.wrapT, t.magFilter, t.minFilter, t.repeat.x, t.repeat.y, t.offset.x, t.offset.y, t.colorSpace].join('|');
  if (!texByPixels.has(key)) texByPixels.set(key, t);
  return texByPixels.get(key);
}

// glTF has no bump map (Godot ignores EXT_materials_bump), so the height canvas becomes a normal map.
// three's bump is screen-space, so the strength is a look-alike, tuned by eye: STRENGTH per bumpScale.
const BUMP_STRENGTH = 3;
function bumpToNormal(bump, scale) {
  const key = bump.uuid + '|' + scale;
  if (normalOf.has(key)) return normalOf.get(key);
  const src = bump.image, w = src.width, h = src.height;
  const c = document.createElement('canvas'); c.width = w; c.height = h;
  const g = c.getContext('2d');
  g.drawImage(src, 0, 0);
  const px = g.getImageData(0, 0, w, h).data, out = g.createImageData(w, h);
  const H = (x, y) => px[(((y + h) % h) * w + ((x + w) % w)) * 4] / 255; // textures tile, so wrap around
  const k = BUMP_STRENGTH * scale;
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const dx = (H(x + 1, y) - H(x - 1, y)) * 0.5, dy = (H(x, y + 1) - H(x, y - 1)) * 0.5; // y grows downward in the image
    let nx = -dx * k, ny = dy * k, nz = 1; // glTF normal maps: +Y = up in the image
    const len = Math.hypot(nx, ny, nz); nx /= len; ny /= len; nz /= len;
    const o = (y * w + x) * 4;
    out.data[o] = (nx * 0.5 + 0.5) * 255; out.data[o + 1] = (ny * 0.5 + 0.5) * 255; out.data[o + 2] = (nz * 0.5 + 0.5) * 255; out.data[o + 3] = 255;
  }
  g.putImageData(out, 0, 0);
  const tex = new THREE.CanvasTexture(c);
  tex.wrapS = bump.wrapS; tex.wrapT = bump.wrapT; tex.magFilter = bump.magFilter; tex.minFilter = bump.minFilter;
  tex.repeat.copy(bump.repeat); tex.offset.copy(bump.offset);
  normalOf.set(key, tex);
  return tex;
}

// glTF knows only the standard PBR material (and "unlit" for MeshBasic). Lambert and the like become standard ones.
function gltfMaterial(m, report) {
  if (swaps.has(m)) return swaps.get(m);
  let out = m;
  if (!m.isMeshStandardMaterial && !m.isMeshBasicMaterial) {
    out = new THREE.MeshStandardMaterial({
      color: m.color, map: m.map ?? null, emissive: m.emissive ?? 0x000000, emissiveMap: m.emissiveMap ?? null, roughness: 1, metalness: 0,
      transparent: m.transparent, opacity: m.opacity, side: m.side, alphaTest: m.alphaTest,
    });
    report.converted.add(m.type);
  } else if (m.transmission > 0) {
    // Godot ignores KHR_materials_transmission: a see-through bottle would turn into a solid white one. Plain alpha instead.
    out = new THREE.MeshStandardMaterial({
      color: m.color, roughness: m.roughness, metalness: m.metalness, transparent: true, opacity: 1 - 0.6 * m.transmission, side: m.side,
    });
    report.converted.add('transmission -> alpha');
  } else if (m.bumpMap && m.isMeshStandardMaterial) {
    out = m.clone(); // keep the game's own material untouched
  }
  if (out.map) out.map = sameTexture(out.map);
  if (out.roughnessMap) out.roughnessMap = sameTexture(out.roughnessMap);
  if (out.bumpMap) {
    const bm = sameTexture(out.bumpMap);
    if (!out.normalMap) { out.normalMap = bumpToNormal(bm, out.bumpScale); out.normalScale = new THREE.Vector2(1, 1); report.bumpToNormal++; }
    out.bumpMap = null;
  }
  // fog:false (the yard seen through the windows) can't be written in glTF: it travels in the name, bake_place.gd reads "|nofog".
  const nofog = m.fog === false;
  const key = JSON.stringify([out.type, out.color?.getHex(), out.roughness, out.metalness, out.opacity, out.transparent, out.side, out.alphaTest, out.emissive?.getHex(), out.emissiveIntensity,
    out.map?.uuid, out.roughnessMap?.uuid, out.normalMap?.uuid, out.normalScale?.x, out.blending, out.vertexColors, nofog, out.depthWrite]);
  if (byKey.has(key)) { swaps.set(m, byKey.get(key)); return byKey.get(key); }
  out.name = `m${++matCount}_${out.color ? out.color.getHexString() : 'x'}${out.map ? '_tex' : ''}${nofog ? '|nofog' : ''}`;
  byKey.set(key, out); swaps.set(m, out);
  return out;
}

// GLTFExporter has no instancing Godot reads: the grass (thousands of blades) becomes one mesh with vertex colours.
function expandInstanced(im) {
  const g = im.geometry, n = im.count, pos = g.attributes.position, nor = g.attributes.normal, uv = g.attributes.uv, idx = g.index;
  const vc = pos.count, ic = idx.count;
  const P = new Float32Array(n * vc * 3), N = new Float32Array(n * vc * 3), U = new Float32Array(n * vc * 2), C = new Float32Array(n * vc * 3);
  const I = new Uint32Array(n * ic);
  const m = new THREE.Matrix4(), nm = new THREE.Matrix3(), v = new THREE.Vector3(), col = new THREE.Color(1, 1, 1);
  for (let i = 0; i < n; i++) {
    im.getMatrixAt(i, m); nm.getNormalMatrix(m);
    if (im.instanceColor) im.getColorAt(i, col);
    for (let k = 0; k < vc; k++) {
      const o = i * vc + k;
      v.fromBufferAttribute(pos, k).applyMatrix4(m); P.set([v.x, v.y, v.z], o * 3);
      v.fromBufferAttribute(nor, k).applyMatrix3(nm).normalize(); N.set([v.x, v.y, v.z], o * 3);
      U.set([uv.getX(k), uv.getY(k)], o * 2);
      C.set([col.r, col.g, col.b], o * 3);
    }
    for (let k = 0; k < ic; k++) I[i * ic + k] = idx.getX(k) + i * vc;
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(P, 3));
  geo.setAttribute('normal', new THREE.BufferAttribute(N, 3));
  geo.setAttribute('uv', new THREE.BufferAttribute(U, 2));
  geo.setAttribute('color', new THREE.BufferAttribute(C, 3));
  geo.setIndex(new THREE.BufferAttribute(I, 1));
  const mesh = new THREE.Mesh(geo, im.material);
  mesh.name = im.name || 'instanced';
  mesh.position.copy(im.position); mesh.quaternion.copy(im.quaternion); mesh.scale.copy(im.scale);
  im.parent.add(mesh);
  return mesh;
}

function prepare(scene) {
  const report = { hidden: {}, converted: new Set(), meshes: 0, instancedExpanded: 0, bumpToNormal: 0 };
  const hide = (o, why) => { o.visible = false; report.hidden[why] = (report.hidden[why] || 0) + 1; };
  const meshes = [];
  let nodeCount = 0;
  scene.traverse((o) => { if (o.isMesh) meshes.push(o); });
  scene.traverse((o) => {
    // userData holds game logic (solids, acoustics, callbacks); the exporter would write it as JSON, 8 MB of it. Keep plain values only.
    const keep = {};
    for (const [k, v] of Object.entries(o.userData)) if (['string', 'number', 'boolean'].includes(typeof v)) keep[k] = v;
    o.userData = keep;
    if (!o.name && o !== scene) o.name = (o.isMesh ? 'Mesh' : o.isGroup ? 'Group' : 'Node') + ++nodeCount; // readable names in the Godot tree
    if (o.isLight) hide(o, 'light');
    else if (o.isPoints) hide(o, 'points (dust, sparks)');
    else if (o.isSprite) hide(o, 'sprite');
    else if (o.isLine) hide(o, 'line');
  });
  for (const o of meshes) {
    const mats = [].concat(o.material);
    if (mats.some((m) => m.visible === false || (m.transparent && m.opacity === 0))) { hide(o, 'invisible (hit boxes, material.visible=false)'); continue; }
    if (mats.some((m) => m.isShaderMaterial)) { hide(o, 'shader mesh (sky dome: colours go to the json)'); continue; }
    if (mats.some((m) => m.blending === THREE.AdditiveBlending)) { hide(o, 'additive glow (sunbeams: glTF cannot say additive)'); continue; }
    if (o.isInstancedMesh) { o.visible = false; const nm = expandInstanced(o); nm.material = gltfMaterial(o.material, report); report.instancedExpanded++; report.meshes++; continue; }
    o.material = Array.isArray(o.material) ? o.material.map((m) => gltfMaterial(m, report)) : gltfMaterial(o.material, report);
    report.meshes++;
  }
  return report;
}

async function download(name, blob) {
  const post = new URLSearchParams(location.search).get('post');
  if (post) { await fetch(post + '?name=' + encodeURIComponent(name), { method: 'POST', body: blob }); return; }
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob); a.download = name;
  document.body.appendChild(a); a.click(); a.remove();
}

async function run() {
  const id = new URLSearchParams(location.search).get('place') || 'cellar';
  const build = PLACES[id];
  if (!build) throw new Error('unknown place "' + id + '": add it to PLACES in tools/export_place.js');
  // The world clock decides day or night in the cellar (sun or moon in the windows). Default = what a new game shows; ?minutes=720 = noon.
  const minutes = new URLSearchParams(location.search).get('minutes');
  if (minutes !== null) { const { state } = await import('../src/state.js'); state.minutes = Number(minutes); }
  const view = await build();
  const scene = view.scene;
  scene.updateMatrixWorld(true);
  const json = placeJson(id, view);
  if (view.site) json.stageColliders = siteColliders(view.site);
  json.worldMinutes = (await import('../src/state.js')).state.minutes;
  // The site leaves the main glb and becomes its own file with every stage visible (Godot shows the stage it is told to).
  let siteGlb = null;
  if (view.site) {
    const root = view.site.object;
    scene.remove(root);
    view.site.setStage(6);
    root.traverse((o) => { o.visible = true; }); // the marking (stage 0 only) too; lights, sprites and hit boxes are hidden by prepare()
    const r = prepare(root);
    siteGlb = await new Promise((res, rej) => new GLTFExporter().parse(root, res, rej, { binary: true, onlyVisible: true }));
    log(`elevator_site.glb ${(siteGlb.byteLength / 1024).toFixed(0)} KB, ${r.meshes} meshes, ${json.stageColliders.length} stage colliders`);
  }
  const report = prepare(scene); // after the json: it reads lights and the sky dome before they are hidden
  const glb = await new Promise((res, rej) => new GLTFExporter().parse(scene, res, rej, { binary: true, onlyVisible: true }));
  const jsonText = JSON.stringify(json, null, 1);
  await download(id + '.glb', new Blob([glb], { type: 'model/gltf-binary' }));
  if (siteGlb) await download('elevator_site.glb', new Blob([siteGlb], { type: 'model/gltf-binary' }));
  await download(id + '.place.json', new Blob([jsonText], { type: 'application/json' }));
  window.exportResult = { id, glbBytes: glb.byteLength, json, report: { ...report, converted: [...report.converted] } };
  log(`${id}.glb ${(glb.byteLength / 1024).toFixed(0)} KB, ${report.meshes} meshes`);
  log(`${json.colliders.length} colliders, ${json.lights.length} lights, ${json.ambient.length} ambient`);
  log('left out: ' + JSON.stringify(report.hidden));
  log('materials converted to standard: ' + [...report.converted].join(', '));
  document.getElementById('status').textContent = 'Gotowe: pobrano ' + id + '.glb i ' + id + '.place.json';
  window.exportDone = true;
}
run().catch((e) => { document.getElementById('status').textContent = 'BLAD: ' + e.message; log(String(e.stack || e)); window.exportError = String(e.stack || e); });
