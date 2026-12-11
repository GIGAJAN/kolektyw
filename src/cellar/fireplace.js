// Open fireplace in the middle of the cellar: a brick hearth with burning
// logs, a rusty steel hood above it and a pipe taking the smoke up.
// The fire is made of glowing sprites that rise and fade, plus sparks,
// smoke and a flickering orange light that casts moving shadows.
import * as THREE from 'three';
import { sootyBricks, rustySteel, surfaceMaterial, glowTexture } from './textures.js';
import { planarBox, ROOM } from './room.js';

const HEARTH = { size: 1.2, height: 0.32 };
const HOOD = { bottom: 1.4, top: 1.85, radius: 0.85 };

export function createFireplace() {
  const g = new THREE.Group();
  const top = HEARTH.height;

  // Brick hearth (also what you bump into when walking)
  const hearth = planarBox(HEARTH.size, top, HEARTH.size, 0, top / 2, 0, surfaceMaterial(sootyBricks(), { bump: 2 }), 1, 0.6);
  g.add(hearth);
  g.userData.solids = [hearth];
  const steel = surfaceMaterial(rustySteel(), { bump: 0.6, metalness: 0.55 });
  const tray = new THREE.Mesh(new THREE.BoxGeometry(0.85, 0.04, 0.85), new THREE.MeshStandardMaterial({ color: 0x1a1612, roughness: 0.9 }));
  tray.position.y = top + 0.02;
  tray.receiveShadow = true;
  g.add(tray);

  // Hood: a square steel funnel, then the pipe to the ceiling.
  const hood = new THREE.Mesh(
    new THREE.CylinderGeometry(0.13, HOOD.radius, HOOD.top - HOOD.bottom, 4, 1, true),
    steel.clone()
  );
  hood.material.side = THREE.DoubleSide;
  hood.rotation.y = Math.PI / 4;
  hood.position.y = (HOOD.top + HOOD.bottom) / 2;
  hood.castShadow = true;
  g.add(hood);
  const pipeLen = ROOM.h - HOOD.top;
  const pipe = new THREE.Mesh(new THREE.CylinderGeometry(0.11, 0.11, pipeLen, 16), steel);
  pipe.position.y = HOOD.top + pipeLen / 2;
  pipe.castShadow = true;
  g.add(pipe);

  const { logs, coals } = addLogs(g, top + 0.04);
  const fire = createFlames(top + 0.1);
  g.add(fire.object);

  // The firelight. Slightly off-centre so shadows aren't perfectly symmetrical.
  const light = new THREE.PointLight(0xff8a3c, 26, 0, 2);
  light.position.set(0.05, top + 0.5, 0.05);
  light.castShadow = true;
  light.shadow.mapSize.set(512, 512); // #362: cheaper; the room is small
  light.shadow.bias = -0.004;
  light.shadow.radius = 3;
  light.shadow.camera.near = 0.1;
  g.add(light);
  // A weak second light so the hood's inside and the ceiling glow a bit.
  const glow = new THREE.PointLight(0xff6a20, 1.2, 4, 2);
  glow.position.set(0, HOOD.bottom - 0.1, 0);
  g.add(glow);

  let time = 0;
  function update(dt) {
    time += dt;
    // Flicker: a few sine waves at odd speeds look like random fire.
    const f = 0.82 + 0.1 * Math.sin(time * 11.3) + 0.06 * Math.sin(time * 23.7 + 1.3) + 0.05 * Math.sin(time * 5.1 + 2);
    light.intensity = 26 * f;
    glow.intensity = 1.2 * f;
    light.position.x = 0.05 + Math.sin(time * 7.1) * 0.03;
    light.position.z = 0.05 + Math.cos(time * 6.3) * 0.03;
    for (const c of coals) c.material.emissiveIntensity = 1.4 + Math.sin(time * c.userData.speed + c.userData.phase) * 0.6;
    for (const l of logs) l.material.emissiveIntensity = 0.9 * f;
    fire.update(dt);
  }
  return { object: g, update };
}

// Crossed logs with glowing ends, and a bed of coals between them.
function addLogs(g, y) {
  const logs = [], coals = [];
  const bark = new THREE.MeshStandardMaterial({ color: 0x2b2018, roughness: 0.95, emissive: 0xff4a10, emissiveIntensity: 0.9 });
  // Only some cracks in the bark glow: emissive comes from a blotchy texture
  const c = document.createElement('canvas');
  c.width = c.height = 64;
  const ctx = c.getContext('2d');
  ctx.fillStyle = '#000'; ctx.fillRect(0, 0, 64, 64);
  for (let i = 0; i < 40; i++) {
    ctx.fillStyle = `rgba(255,${80 + Math.random() * 80},40,${0.3 + Math.random() * 0.6})`;
    ctx.fillRect(Math.random() * 64, Math.random() * 64, 1 + Math.random() * 3, 3 + Math.random() * 12);
  }
  bark.emissiveMap = new THREE.CanvasTexture(c);
  const placements = [
    [0, 0.06, -0.12, 0.3], [0, 0.06, 0.12, -0.25], [-0.1, 0.15, 0, Math.PI / 2 + 0.2], [0.12, 0.15, 0.02, Math.PI / 2 - 0.35],
  ];
  for (const [x, dy, z, rot] of placements) {
    const log = new THREE.Mesh(new THREE.CylinderGeometry(0.055, 0.065, 0.62, 10), bark.clone());
    log.position.set(x, y + dy, z);
    log.castShadow = true;
    log.rotation.set(0, rot, Math.PI / 2); // lie flat, pointing along `rot`
    g.add(log);
    logs.push(log);
  }
  for (let i = 0; i < 28; i++) {
    const coal = new THREE.Mesh(
      new THREE.DodecahedronGeometry(0.02 + Math.random() * 0.025),
      new THREE.MeshStandardMaterial({ color: 0x221510, roughness: 1, emissive: 0xff5a18, emissiveIntensity: 1.5 })
    );
    const a = Math.random() * Math.PI * 2, r = Math.random() * 0.25;
    coal.position.set(Math.cos(a) * r, y + 0.015, Math.sin(a) * r);
    coal.userData = { speed: 1 + Math.random() * 3, phase: Math.random() * 6 };
    g.add(coal);
    coals.push(coal);
  }
  return { logs, coals };
}

// Flames, sparks and smoke as little particles that are born, rise and die.
function createFlames(baseY) {
  const group = new THREE.Group();
  const flameTex = glowTexture(1.6);
  const flames = [];
  for (let i = 0; i < 34; i++) {
    const s = new THREE.Sprite(new THREE.SpriteMaterial({
      map: flameTex, color: 0xffa040, blending: THREE.AdditiveBlending, depthWrite: false, transparent: true,
    }));
    s.userData.age = Math.random(); // start at different stages
    flames.push(s);
    group.add(s);
  }
  // Steady glow at the base of the fire
  const core = new THREE.Sprite(new THREE.SpriteMaterial({
    map: glowTexture(1), color: 0xff7a20, blending: THREE.AdditiveBlending, depthWrite: false, transparent: true, opacity: 0.7,
  }));
  core.scale.set(1.0, 0.6, 1);
  core.position.y = baseY + 0.05;
  group.add(core);

  const sparkCount = 40;
  const sparkGeo = new THREE.BufferGeometry();
  const sparkPos = new Float32Array(sparkCount * 3);
  const sparkVel = [], sparkAge = [];
  sparkGeo.setAttribute('position', new THREE.BufferAttribute(sparkPos, 3));
  const sparks = new THREE.Points(sparkGeo, new THREE.PointsMaterial({
    map: glowTexture(1), color: 0xffb060, size: 0.025, blending: THREE.AdditiveBlending, depthWrite: false, transparent: true,
  }));
  for (let i = 0; i < sparkCount; i++) { sparkVel.push(new THREE.Vector3()); sparkAge.push(Math.random() * 3); }
  group.add(sparks);

  const smokeTex = glowTexture(1);
  const smoke = [];
  for (let i = 0; i < 12; i++) {
    const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: smokeTex, color: 0x4a4640, depthWrite: false, transparent: true, opacity: 0 }));
    s.userData.age = Math.random() * 2.5;
    smoke.push(s);
    group.add(s);
  }

  const color = new THREE.Color(), hot = new THREE.Color(0xfff0a0), cool = new THREE.Color(0xff3a08);
  function update(dt) {
    for (const s of flames) {
      const d = s.userData;
      d.age += dt / (d.life || 1);
      if (d.age >= 1) { // re-spawn at the bottom of the fire
        d.age = 0;
        d.life = 0.5 + Math.random() * 0.5;
        d.x = (Math.random() - 0.5) * 0.36; d.z = (Math.random() - 0.5) * 0.36;
        d.size = 0.24 + Math.random() * 0.22;
        d.sway = Math.random() * 6;
      }
      const a = d.age;
      s.position.set(d.x * (1 - a * 0.7) + Math.sin(a * 6 + d.sway) * 0.03, baseY + a * 0.7, d.z * (1 - a * 0.7));
      const w = d.size * (1 - a * 0.75);
      s.scale.set(w, w * 1.8, 1);
      color.copy(hot).lerp(cool, Math.min(1, a * 1.4));
      s.material.color.copy(color);
      s.material.opacity = Math.sin(Math.min(1, a * 4) * Math.PI / 2) * (1 - a) * 0.9;
    }
    for (let i = 0; i < sparkCount; i++) {
      sparkAge[i] += dt;
      if (sparkAge[i] > 1.6) {
        sparkAge[i] = Math.random() * 0.3;
        sparkPos.set([(Math.random() - 0.5) * 0.3, baseY + 0.1, (Math.random() - 0.5) * 0.3], i * 3);
        sparkVel[i].set((Math.random() - 0.5) * 0.3, 0.6 + Math.random() * 0.9, (Math.random() - 0.5) * 0.3);
      }
      sparkVel[i].x += (Math.random() - 0.5) * dt * 2;
      sparkPos[i * 3] += sparkVel[i].x * dt;
      sparkPos[i * 3 + 1] = Math.min(sparkPos[i * 3 + 1] + sparkVel[i].y * dt, HOOD.top);
      sparkPos[i * 3 + 2] += sparkVel[i].z * dt;
    }
    sparkGeo.attributes.position.needsUpdate = true;
    for (const s of smoke) {
      const d = s.userData;
      d.age += dt;
      if (d.age > 2.5) { d.age = 0; d.x = (Math.random() - 0.5) * 0.2; d.z = (Math.random() - 0.5) * 0.2; }
      const a = d.age / 2.5;
      // Smoke rises into the hood and narrows towards the pipe
      s.position.set(d.x * (1 - a), baseY + 0.4 + a * (HOOD.top - baseY - 0.3), d.z * (1 - a));
      const w = 0.25 + a * 0.35;
      s.scale.set(w, w, 1);
      s.material.opacity = Math.sin(a * Math.PI) * 0.22;
    }
  }
  return { object: group, update };
}
