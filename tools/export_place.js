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
  // The raid depot (src/raid/depot2/depot2.js) without its logic: no guards, dog, signalman, loot, scrap heaps, office alarm or live wires.
  // The zones are built but never switched off by distance; the ground, the ditch banks and the culvert floor are named for walk collision.
  depot: async () => {
    const D = '../src/raid/depot2/';
    const [{ attachSky }, { TORCH_TONE }, { parkVehicle }, { buildTrackLayout }, { createZone }, { createTerrain }, { createTracks }, { placeWagons }, { createStation },
      { createWorks }, { createWarehouseYard }, { createGraveyard }, { createTrees }, { createOfficeBlock }, data] = await Promise.all([
      import('../src/world/sky.js'), import('../src/data/flashlight.js'), import('../src/raid/exits.js'), import(D + 'trackLayout.js'), import(D + 'kit.js'), import(D + 'terrain.js'),
      import(D + 'tracks.js'), import(D + 'rollingStock.js'), import(D + 'station.js'), import(D + 'works.js'), import(D + 'warehouseYard.js'), import(D + 'graveyard.js'),
      import(D + 'trees.js'), import(D + 'officeBlock.js'), import('../src/data/depot2.js')]);
    const { MAP, FOG, PERF, PLACES: P, STANDING, TRACKS: T } = data;
    const camera = new THREE.PerspectiveCamera(75, 16 / 9, 0.05, FOG.camFar);
    const scene = new THREE.Scene();
    scene.background = new THREE.Color(FOG.sky);
    scene.fog = new THREE.Fog(FOG.color, FOG.near, FOG.far);
    const colliders = [];
    scene.add(new THREE.AmbientLight(0x6b7a6b, 0.5));
    const moon = new THREE.DirectionalLight(0x9fb0c0, 0.35);
    moon.castShadow = true; // in the game it switches on after the first frame; Godot's sun shadow follows the camera by itself
    moon.position.set(-24, 42, 18);
    scene.add(moon, moon.target);
    const layout = buildTrackLayout();
    const terrain = createTerrain({ scene, colliders });
    createTracks({ scene, layout, colliders });
    const train = createZone('train', { x0: -15, x1: 35, z0: -2, z1: 12 }, colliders);
    scene.add(train.group);
    placeWagons(train, STANDING.goodsTrain.centresX.map((x) => ({ kind: 'box', x, z: T.loopZ })));
    createStation({ scene, colliders });
    createWorks({ scene, colliders, layout });
    createWarehouseYard({ scene, colliders });
    createGraveyard({ scene, colliders });
    createTrees({ scene, colliders, layout });
    for (const [x0, x1, z0, z1] of [[MAP.minX, MAP.maxX, MAP.minZ - 1, MAP.minZ], [MAP.minX, MAP.maxX, MAP.maxZ, MAP.maxZ + 1],
      [MAP.minX - 1, MAP.minX, MAP.minZ, MAP.maxZ], [MAP.maxX, MAP.maxX + 1, MAP.minZ, MAP.maxZ]]) {
      colliders.push(new THREE.Box3(new THREE.Vector3(x0, 0, z0), new THREE.Vector3(x1, 3, z1))); // the invisible wall round the map
    }
    const car = new THREE.Group();
    scene.add(car);
    const spawn = { position: new THREE.Vector3(), lookAt: new THREE.Vector3() };
    const EXITS = { lada: { x: P.carSpot.x, z: P.carSpot.z, rot: Math.PI / 2 + 0.9, toward: { x: 0, z: 128 } } };
    parkVehicle({ car, spots: EXITS, spawn, colliders, id: 'lada' });
    // The kantor and the transformer hut (look + their doors as closed boxes); the player is a stub, nothing here runs.
    createOfficeBlock({ scene, colliders, camera, player: {}, isPlaying: () => false, here: () => false });
    const sky = attachSky(scene, { camera, outdoor: true, moon, stealth: true });
    sky.update(0.016);
    // Walk collision for the uneven ground: the ground with its holes, the two ditch banks, the culvert floor and its ramp (all mud-coloured or the ground plane).
    const walkMeshes = [];
    let n = 0;
    scene.getObjectByName('terrain').traverse((o) => {
      if (!o.isMesh) return;
      const mud = o.material.color?.getHex() === data.BUILD_COLORS.mud;
      if (o.geometry.type === 'ShapeGeometry' || (mud && !o.isInstancedMesh)) { o.name = 'Walk' + ++n; walkMeshes.push(o.name); }
    });
    // The works hall's two inspection pits (the game walks them by groundAt()): a flat floor and a sloped ramp as thick boxes, rotX in radians.
    const { pits, PIT } = await import(D + 'pits.js');
    const walkBoxes = [];
    for (const p of pits) {
      const th = Math.atan2(PIT.depth, PIT.ramp), len = Math.hypot(PIT.ramp, PIT.depth), t = 0.3, w = p.x1 - p.x0;
      walkBoxes.push({ center: [(p.x0 + p.x1) / 2, -PIT.depth - t / 2, (p.z0 + PIT.ramp + p.z1) / 2], size: [w, t, p.z1 - p.z0 - PIT.ramp], rotX: 0 });
      walkBoxes.push({ center: [p.x, -PIT.depth / 2 - (t / 2) * Math.cos(th), p.z0 + PIT.ramp / 2 - (t / 2) * Math.sin(th)], size: [w, t, len], rotX: th });
    }
    return { scene, colliders, spawn, far: FOG.camFar, walkMeshes, walkBoxes, toneMapping: THREE.ACESFilmicToneMapping, exposure: TORCH_TONE.exposure };
  },
  // The raid place: the location's own create() (scene, fog, sky, spawn, tone mapping) with the building in it.
  testBuilding: async () => {
    const { testBuilding } = await import('../src/raid/testBuildingLocation.js');
    const camera = new THREE.PerspectiveCamera(75, 16 / 9, 0.05, 400);
    return testBuilding.create({ camera, isPlaying: () => true });
  },
};

// ONE old building as its own model (#461): ?place=depot&building=warehouse writes <building>.glb + <building>.place.json.
// Everything is shifted so the building body's centre is x/z = 0 and the floor is y = 0; the colliders are the game's own boxes shifted the same way.
// `centre` is the middle of the body in the JS building's local x/z; `body` its half sizes there (the plan rect is fitted to it).
const BUILDINGS = {
  warehouse: async () => {
    const { createWarehouse } = await import('../src/raid/depotWarehouse.js');
    const w = createWarehouse();
    w.place(0, 0);
    const centre = [0, -6]; // main shed z -12..12 plus the south annex z -24..-12, x -5..5
    const scene = new THREE.Scene();
    w.group.position.set(-centre[0], 0, -centre[1]);
    scene.add(w.group);
    const off = new THREE.Vector3(-centre[0], 0, -centre[1]);
    const colliders = w.colliders.map((b) => b.clone().translate(off));
    return { scene, colliders, spawn: { position: new THREE.Vector3(), lookAt: new THREE.Vector3(0, 0, 1) }, body: { halfX: 5, halfZ: 18 }, door: w.door };
  },
  // The four old station-area buildings for depot 6 (#554). Their world coordinates are the same as in depot 2, so the model keeps its
  // world scale and is placed at `centre` again in Godot (shells.json oldModels "at"): nothing is stretched. Shell and rooms go in together.
  waterTower: async () => centred(async (scene) => {
    const { createWaterTower } = await import('../src/raid/depotWaterTower.js');
    const t = createWaterTower(0, 0);
    scene.add(t.group);
    return t.colliders;
  }, [0, 0], { halfX: 2.5, halfZ: 2.5 }),
  guardHut: async () => centred(async (scene) => {
    const { createGuardHut } = await import('../src/raid/guardHut.js');
    const h = createGuardHut().place(0, 0);
    scene.add(h.group);
    return h.colliders();
  }, [0, 0], { halfX: 2.5, halfZ: 3 }),
  signalBox: async () => centred(async (scene, colliders) => {
    const { createZone } = await import('../src/raid/depot2/kit.js');
    const { signalShell, signalInside } = await import('../src/raid/depot2/signalBox.js');
    const zone = createZone('station', { x0: -95, x1: 40, z0: -22, z1: 32 }, colliders);
    scene.add(zone.group);
    signalShell(zone);
    scene.add(signalInside(colliders).group);
    return colliders;
  }, [-87, -11], { halfX: 3, halfZ: 3 }),
  // The station building and its wing in one model (body = both rects together: x -12.25..12.25, z -18..-5).
  station: async () => centred(async (scene, colliders) => {
    const { createZone } = await import('../src/raid/depot2/kit.js');
    const { stationShell, stationInside } = await import('../src/raid/depot2/stationBuilding.js');
    const zone = createZone('station', { x0: -95, x1: 40, z0: -22, z1: 32 }, colliders);
    scene.add(zone.group);
    stationShell(zone);
    scene.add(stationInside(colliders).group);
    return colliders;
  }, [0, -11.5], { halfX: 12.25, halfZ: 6.5 }),
  // The wagon graveyard of depot 6 (#558): aged wagons, the loco skeleton, wheelset and sleeper stacks (colliders) and the JS bushes and weeds,
  // WITHOUT the garages (depot 6 has its own). World coordinates as in depot 2, placed with oldModels "at" (same seed 311 as graveyard.js).
  graveyard: async () => centred(async (scene, colliders) => {
    const { createZone, rng } = await import('../src/raid/depot2/kit.js');
    const { placeAgedWagons } = await import('../src/raid/depot2/rollingStock.js');
    const { buildLoco } = await import('../src/raid/depot2/locoSkeleton.js');
    const { buildProps } = await import('../src/raid/depot2/graveyardProps.js');
    const { GRAVEYARD: G } = await import('../src/data/depot2.js');
    const zone = createZone('graveyard', { x0: 0, x1: 112, z0: 88, z1: 160 }, colliders);
    scene.add(zone.group);
    const r = rng(311);
    placeAgedWagons(zone, G.wagons);
    buildLoco(zone, G.loco, r);
    buildProps(zone, r, G.wagons, { noBushes: true, noWeeds: true }); // the Godot growth plants bushes and weeds as PS1 cards (#558)
    return colliders;
  }, [75, 100], { halfX: 37, halfZ: 12 }),
  // The TGM23-like shunter of the JS depot (#562), built along +z with the rails at y = 0; depot 6 puts it on its tracks (rolling.json "model").
  shunter: async () => centred(async (scene) => {
    const { createShunter } = await import('../src/raid/depotTrain.js');
    scene.add(createShunter(23).group);
    return [];
  }, [0, 0], { halfX: 1.6, halfZ: 4.6 }),
  // The covered goods wagon of the JS depot (#565) in three variants (seed = graffiti sides + door roll), along +z, rails at y = 0.
  boxWagon1: async () => centred(async (scene) => {
    const { createBoxWagon } = await import('../src/raid/depotTrain.js');
    scene.add(createBoxWagon(11).group);
    return [];
  }, [0, 0], { halfX: 1.7, halfZ: 6.7 }),
  boxWagon2: async () => centred(async (scene) => {
    const { createBoxWagon } = await import('../src/raid/depotTrain.js');
    scene.add(createBoxWagon(29).group);
    return [];
  }, [0, 0], { halfX: 1.7, halfZ: 6.7 }),
  boxWagon3: async () => centred(async (scene) => {
    const { createBoxWagon } = await import('../src/raid/depotTrain.js');
    scene.add(createBoxWagon(47).group);
    return [];
  }, [0, 0], { halfX: 1.7, halfZ: 6.7 }),
};

// Shared by the four above: `fill(scene, colliders)` builds the thing in world coordinates (and may return its own collider list);
// everything is then shifted by -centre so the model sits at x/z = 0 with the floor at y = 0.
async function centred(fill, centre, body) {
  const scene = new THREE.Scene();
  const inner = new THREE.Group();
  scene.add(inner);
  const list = [];
  const own = await fill(inner, list);
  const off = new THREE.Vector3(-centre[0], 0, -centre[1]);
  inner.position.copy(off);
  const colliders = (own || list).map((b) => b.clone().translate(off));
  return { scene, colliders, spawn: { position: new THREE.Vector3(), lookAt: new THREE.Vector3(0, 0, 1) }, body };
}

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
    walkBoxes: view.walkBoxes ?? null, // extra collision boxes that may be tilted (rotX), for ramps and pits
    walkMeshes: view.walkMeshes ?? null, // meshes that get trimesh walk collision in Godot (uneven ground: the depot's ditch)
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
  const vc = pos.count, ic = idx ? idx.count : vc; // a non-indexed geometry (depot2 pieces) is its own triangle list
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
      if (uv) U.set([uv.getX(k), uv.getY(k)], o * 2);
      C.set([col.r, col.g, col.b], o * 3);
    }
    for (let k = 0; k < ic; k++) I[i * ic + k] = (idx ? idx.getX(k) : k) + i * vc;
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
  const qs = new URLSearchParams(location.search);
  const building = qs.get('building');
  const id = building || qs.get('place') || 'cellar';
  const build = building ? BUILDINGS[building] : PLACES[id];
  if (!build) throw new Error('unknown place "' + id + '": add it to PLACES in tools/export_place.js');
  // The world clock decides day or night in the cellar (sun or moon in the windows). Default = what a new game shows; ?minutes=720 = noon.
  const minutes = new URLSearchParams(location.search).get('minutes');
  if (minutes !== null) { const { state } = await import('../src/state.js'); state.minutes = Number(minutes); }
  const view = await build();
  const scene = view.scene;
  scene.updateMatrixWorld(true);
  const json = placeJson(id, view);
  if (building) { // a building is a model, not a place: no sky, lights, fog or spawn of its own
    scene.updateMatrixWorld(true);
    const bb = new THREE.Box3().setFromObject(scene);
    json.building = { body: view.body, bounds: { min: vec(bb.min), max: vec(bb.max) } };
    for (const k of ['lights', 'ambient', 'spawn', 'fog', 'background', 'sky', 'worldMinutes', 'groundY', 'toneMapping', 'exposure', 'ceiling', 'far', 'walkBoxes', 'walkMeshes']) delete json[k];
  }
  if (view.site) json.stageColliders = siteColliders(view.site);
  if (!building) json.worldMinutes = (await import('../src/state.js')).state.minutes;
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
  log(`${json.colliders.length} colliders` + (building ? '' : `, ${json.lights.length} lights, ${json.ambient.length} ambient`));
  log('left out: ' + JSON.stringify(report.hidden));
  log('materials converted to standard: ' + [...report.converted].join(', '));
  document.getElementById('status').textContent = 'Gotowe: pobrano ' + id + '.glb i ' + id + '.place.json';
  window.exportDone = true;
}
run().catch((e) => { document.getElementById('status').textContent = 'BLAD: ' + e.message; log(String(e.stack || e)); window.exportError = String(e.stack || e); });
