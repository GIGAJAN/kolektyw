// The base: an old cellar under a communist-era block of flats.
// Puts together the room, fireplace, props, the sunny yard outside the
// windows, sunbeams with floating dust, and a mouse camera to look around.
import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { createRoom, createDoor, createOutside, ROOM, WINDOWS } from './room.js';
import { createFireplace } from './fireplace.js';
import { createProps } from './props.js';
import { glowTexture } from './textures.js';
import { makeClickable } from '../pick.js';

// Direction the sunlight travels (from the yard, down through the windows).
const SUN_DIR = new THREE.Vector3(-1.2, -2.0, 3).normalize();

export function createCellarView(renderer, { onDoor }) {
  const scene = new THREE.Scene();
  const fog = 0x16130f; // dark, warm, a bit smoky
  scene.background = new THREE.Color(fog);
  scene.fog = new THREE.Fog(fog, 6, 18);

  scene.add(createRoom(), createProps(), createOutside());
  const door = createDoor();
  scene.add(door);
  const fireplace = createFireplace();
  scene.add(fireplace.object);

  addSunlight(scene);
  const dust = addSunbeams(scene);

  // Faint cold fill so corners far from the fire aren't pitch black.
  scene.add(new THREE.HemisphereLight(0x8494a6, 0x2a2018, 0.45));

  const camera = new THREE.PerspectiveCamera(65, innerWidth / innerHeight, 0.05, 400);
  camera.position.set(-3.0, 1.55, 3.9);
  const controls = new OrbitControls(camera, renderer.domElement);
  controls.target.set(0.8, 0.85, -0.6);
  controls.enableDamping = true;
  controls.enablePan = false;
  controls.minDistance = 0.6;
  controls.maxDistance = 5.5;
  controls.update();

  makeClickable(renderer.domElement, camera, door, {
    isActive: () => controls.enabled,
    onClick: onDoor,
    text: 'Drzwi: idź na wyprawę',
  });

  // Keep the camera inside the cellar walls.
  const inside = new THREE.Box3(
    new THREE.Vector3(-ROOM.w / 2 + 0.25, 0.3, -ROOM.d / 2 + 0.25),
    new THREE.Vector3(ROOM.w / 2 - 0.25, ROOM.h - 0.2, ROOM.d / 2 - 0.25)
  );

  return {
    scene, camera, controls,
    toneMapping: THREE.ACESFilmicToneMapping,
    exposure: 1.45,
    update(dt) {
      controls.update();
      camera.position.clamp(inside.min, inside.max);
      fireplace.update(dt);
      dust.update(dt);
    },
  };
}

// Sunlight from outside. The walls block it, so it only gets in through
// the windows and paints two bright patches (with bar shadows) on the floor.
function addSunlight(scene) {
  const sun = new THREE.DirectionalLight(0xfff1d6, 4.5);
  sun.target.position.set(0, 0, -2);
  sun.position.copy(sun.target.position).addScaledVector(SUN_DIR, -14);
  sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048);
  const cam = sun.shadow.camera;
  cam.left = cam.bottom = -9; cam.right = cam.top = 9;
  cam.near = 1; cam.far = 40;
  sun.shadow.bias = -0.0005;
  sun.shadow.normalBias = 0.02;
  scene.add(sun, sun.target);

  // Soft daylight spilling in under each window.
  for (const win of WINDOWS) {
    const spill = new THREE.PointLight(0xc8d6e8, 1.6, 6, 2);
    spill.position.set(win.x, (win.bottom + win.top) / 2 - 0.1, -ROOM.d / 2 + 0.35);
    scene.add(spill);
  }
}

// Faint beams of light from each window to the floor, with dust floating in them.
function addSunbeams(scene) {
  const beamMat = new THREE.MeshBasicMaterial({
    vertexColors: true, transparent: true, opacity: 0.12, blending: THREE.AdditiveBlending,
    depthWrite: false, side: THREE.DoubleSide,
  });
  const beams = [];
  for (const win of WINDOWS) {
    const z = -ROOM.d / 2;
    const corners = [
      [win.x - win.width / 2, win.bottom], [win.x + win.width / 2, win.bottom],
      [win.x + win.width / 2, win.top], [win.x - win.width / 2, win.top],
    ].map(([x, y]) => new THREE.Vector3(x, y, z));
    // Follow the sun direction from each window corner down to the floor
    const floorCorners = corners.map((c) => c.clone().addScaledVector(SUN_DIR, c.y / -SUN_DIR.y));
    const pos = [], col = [];
    const bright = [1, 0.95, 0.85], dim = [0.15, 0.14, 0.12];
    for (let i = 0; i < 4; i++) {
      const a = corners[i], b = corners[(i + 1) % 4], c = floorCorners[(i + 1) % 4], d = floorCorners[i];
      for (const [p, k] of [[a, bright], [b, bright], [c, dim], [a, bright], [c, dim], [d, dim]]) {
        pos.push(p.x, p.y, p.z); col.push(...k);
      }
    }
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
    geo.setAttribute('color', new THREE.Float32BufferAttribute(col, 3));
    scene.add(new THREE.Mesh(geo, beamMat));
    beams.push({ corners, floorCorners });
  }

  // Dust specks that drift slowly inside the beams.
  const perBeam = 140;
  const count = perBeam * beams.length;
  const seeds = [];
  const positions = new Float32Array(count * 3);
  for (let i = 0; i < count; i++) seeds.push({ s: Math.random(), u: Math.random(), v: Math.random(), speed: 0.01 + Math.random() * 0.03, phase: Math.random() * 6 });
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(positions, 3));
  const points = new THREE.Points(geo, new THREE.PointsMaterial({
    map: glowTexture(1), color: 0xfff2d8, size: 0.012, transparent: true, opacity: 0.8,
    blending: THREE.AdditiveBlending, depthWrite: false,
  }));
  scene.add(points);

  const p = new THREE.Vector3(), top = new THREE.Vector3(), bottom = new THREE.Vector3();
  let time = 0;
  function update(dt) {
    time += dt;
    for (let i = 0; i < count; i++) {
      const sd = seeds[i];
      const { corners: c, floorCorners: f } = beams[Math.floor(i / perBeam)];
      sd.s = (sd.s + sd.speed * dt) % 1; // slowly sink along the beam
      const u = sd.u + Math.sin(time * 0.3 + sd.phase) * 0.05, v = sd.v + Math.cos(time * 0.2 + sd.phase) * 0.05;
      // Point inside the window rectangle, then slide it along the beam
      top.copy(c[0]).lerp(c[1], u).lerp(c[3].clone().lerp(c[2], u), v);
      bottom.copy(f[0]).lerp(f[1], u).lerp(f[3].clone().lerp(f[2], u), v);
      p.copy(top).lerp(bottom, 0.05 + sd.s * 0.9);
      positions.set([p.x, p.y, p.z], i * 3);
    }
    geo.attributes.position.needsUpdate = true;
  }
  return { update };
}
