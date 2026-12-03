// The guard's cigarette (a papirosa hanging from the corner of his mouth) and its smoke.
// While he smokes: every few seconds he draws on it (the ember glows bright, his head
// tips back a little), then breathes out a grey puff; between drags a thin wisp curls up
// from the tip. Smoke is a handful of soft sprites, reused, drifting up and fading.
//
// guardModel.js calls addCigarette() once when it builds him and animateSmoking() every
// frame; the AI only says when he smokes, with setSmoking() (src/raid/guardModel.js).
import * as THREE from 'three';

const PAPER = 0xe8dfc8;       // palette: paper-warm cream
const EMBER_DIM = 0x4a1a10;
const EMBER_HOT = 0xffb060;   // a touch hotter than the stove's #ff8a3c while he draws
const SMOKE = 0x9a978c;       // grey smoke, a little warmer than concrete #8f8d84

const CYCLE = 5.5;            // s from one drag to the next
const INHALE = 0.9;           // s drawing on it
const EXHALE_AT = 1.5;        // s into the cycle he breathes out
const POOL = 12;

let smokeTex = null;
function smokeTexture() {
  if (smokeTex) return smokeTex;
  const c = document.createElement('canvas');
  c.width = c.height = 32;
  const g = c.getContext('2d');
  const grad = g.createRadialGradient(16, 16, 1, 16, 16, 16);
  grad.addColorStop(0, 'rgba(255,255,255,0.9)');
  grad.addColorStop(0.5, 'rgba(255,255,255,0.35)');
  grad.addColorStop(1, 'rgba(255,255,255,0)');
  g.fillStyle = grad;
  g.fillRect(0, 0, 32, 32);
  smokeTex = new THREE.CanvasTexture(c);
  return smokeTex;
}

/**
 * Builds the cigarette on the head (at the left corner of the mouth, as he sees it) and the
 * pool of smoke sprites on the guard himself, so the smoke stays in the air as his head moves.
 * R and sy are the head radius and stretch, mouth = [x, y] in units of R like the face.
 */
export function addCigarette(guard, headPivot, R, sy, surf) {
  const cig = new THREE.Group();
  const x = 0.24 * R, y = -0.5 * R * sy;
  cig.position.set(x, y, surf(x, y) - 0.004);
  cig.rotation.set(0.38, 0.42, 0);                 // drooping down, out to the side
  headPivot.add(cig);
  const len = 0.075;
  const paper = new THREE.Mesh(new THREE.CylinderGeometry(0.0055, 0.0055, len, 6),
    new THREE.MeshLambertMaterial({ color: PAPER }));
  paper.rotation.x = Math.PI / 2;
  paper.position.z = len / 2;
  cig.add(paper);
  const emberMat = new THREE.MeshBasicMaterial({ color: EMBER_DIM });
  const ember = new THREE.Mesh(new THREE.BoxGeometry(0.012, 0.012, 0.01), emberMat);
  ember.position.z = len + 0.004;
  cig.add(ember);
  cig.visible = false;

  const smoke = [];
  for (let i = 0; i < POOL; i++) {
    const s = new THREE.Sprite(new THREE.SpriteMaterial({
      map: smokeTexture(), color: SMOKE, transparent: true, opacity: 0, depthWrite: false,
    }));
    s.visible = false;
    guard.add(s);
    smoke.push({ s, life: 0, max: 1, vel: new THREE.Vector3(), grow: 0, base: 0, alpha: 0 });
  }
  return { cig, ember, emberMat, smoke };
}

const _p = new THREE.Vector3();
const _q = new THREE.Vector3();
const _hot = new THREE.Color(EMBER_HOT);
const _dim = new THREE.Color(EMBER_DIM);

function emit(guard, pool, from, { size, grow, life, alpha, vel }) {
  const free = pool.find((p) => p.life <= 0) ?? pool[0];
  free.s.position.copy(from);
  free.vel.copy(vel);
  free.life = free.max = life;
  free.base = size;
  free.grow = grow;
  free.alpha = alpha;
  free.s.visible = true;
}

/** Called from animateGuard: the drag cycle, the ember, and the smoke drifting off. */
export function animateSmoking(guard, dt) {
  const u = guard.userData;
  const sm = u.smoke;
  if (!sm) return;
  sm.cig.visible = !!u.smoking;

  if (u.smoking) {
    u.smokeT = (u.smokeT ?? Math.random() * CYCLE) + dt;
    const t = u.smokeT % CYCLE;
    // Glow: up while he draws, then slowly back down.
    const glow = t < INHALE ? t / INHALE : Math.max(0, 1 - (t - INHALE) / 1.2);
    sm.emberMat.color.copy(_dim).lerp(_hot, 0.25 + glow * 0.75);
    // A little lift of the chin on the drag (not while asleep: he doesn't smoke asleep).
    u.parts.headPivot.rotation.x -= Math.sin(Math.min(1, t / INHALE) * Math.PI) * 0.12;

    // Wisp from the tip, now and then.
    u.wispT = (u.wispT ?? 0) - dt;
    if (u.wispT <= 0) {
      u.wispT = 0.35;
      guard.worldToLocal(sm.ember.getWorldPosition(_p));
      emit(guard, sm.smoke, _p, { size: 0.04, grow: 0.12, life: 2.2, alpha: 0.35, vel: _q.set((Math.random() - 0.5) * 0.04, 0.22, (Math.random() - 0.5) * 0.04) });
    }
    // The puff: a few bigger clouds forward out of the mouth.
    if (t >= EXHALE_AT && !u.exhaled) {
      u.exhaled = true;
      guard.worldToLocal(sm.cig.getWorldPosition(_p));
      for (let i = 0; i < 3; i++) {
        emit(guard, sm.smoke, _p, { size: 0.06, grow: 0.35, life: 1.8 + i * 0.2, alpha: 0.5, vel: _q.set((Math.random() - 0.5) * 0.1, 0.12 + i * 0.03, 0.35 - i * 0.08) });
      }
    }
    if (t < EXHALE_AT) u.exhaled = false;
  }

  // Smoke drifts up, spreads and fades, smoking or not (the last puff finishes on its own).
  for (const p of sm.smoke) {
    if (p.life <= 0) continue;
    p.life -= dt;
    if (p.life <= 0) { p.s.visible = false; continue; }
    const age = 1 - p.life / p.max;
    p.vel.multiplyScalar(1 - dt * 0.8);
    p.vel.y += dt * 0.05;
    p.s.position.addScaledVector(p.vel, dt);
    p.s.scale.setScalar(p.base + p.grow * age);
    p.s.material.opacity = p.alpha * Math.sin(Math.min(1, age * 4) * Math.PI / 2) * (1 - age);
  }
}
