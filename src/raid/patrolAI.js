// A radar base soldier. Simpler and harsher than the drunk railway guard
// (guardAI.js): sober, silent, no shooting and no bribe. If he keeps you in his
// narrow beam for a moment, you are caught (onCaught). Standing still makes you
// unhearable, walls block his eyes. Numbers: PATROL_TUNING in src/data/guards.js.
//
//   patrol  -> walks the route
//   investigate -> heard something: turns towards it and goes there for a few seconds
import * as THREE from 'three';
import { PATROL_TUNING as T } from '../data/guards.js';
import { createGuard, animateGuard, aimBeam } from './guardModel.js';
import { SPOT, DOORS, HEARING, EYE } from '../data/stealth.js';
import { hearThreshold, hearingMargin, sightMargin, eyeSensitivity, fillFactor, coverOfHits, moveLevelOf, beamStrength } from './detection.js';

const _v = new THREE.Vector3();
const _ray = new THREE.Ray();
const _hit = new THREE.Vector3();
const _fwd = new THREE.Vector3();
const _eyes = new THREE.Vector3();
const _doorMid = new THREE.Vector3();

export class Patrol {
  // route: [{x, z}] a loop. onSpot(level 0..1): how close you are to being caught.
  constructor({ scene, route, startIndex, colliders, doors = [], onCaught, onSpot }) {
    this.scene = scene;
    this.route = route.map((p) => new THREE.Vector3(p.x, 0, p.z));
    this.colliders = colliders;
    this.doors = doors;          // doors.js: he remembers which he saw shut (#151)
    this.doorsSeen = new Map();
    this.onCaught = onCaught;
    this.onSpot = onSpot ?? (() => {});
    this.model = createGuard('suchar'); // the dry, thin one: a soldier in a too-big coat
    // No real spotlight: the visible cone is enough, and a scene must keep the same number of
    // lights as the other buildings (see generator/assemble.js), or the shaders get slow.
    this.model.userData.parts.light.visible = false;
    scene.add(this.model);
    this.idx = startIndex % this.route.length;
    this.model.position.copy(this.route[this.idx]);
    this.idx = (this.idx + 1) % this.route.length;
    this.faceTo(this.route[this.idx], 99);
    this.state = 'patrol';
    this.timer = 0;
    this.age = 0;
    this.spot = 0;
    this.target = new THREE.Vector3();
    this.stride = 0;
    this.blocked = false;
    this.blockedT = 0;
    this.sound = null; // set by hazards/patrol.js once audio is running
  }

  faceTo(point, dt) {
    _v.subVectors(point, this.model.position).setY(0);
    if (_v.lengthSq() < 1e-4) return;
    const want = Math.atan2(_v.x, _v.z); // the guard model faces +z
    let diff = want - this.model.rotation.y;
    diff = (((diff + Math.PI) % (Math.PI * 2)) + Math.PI * 2) % (Math.PI * 2) - Math.PI;
    this.model.rotation.y += THREE.MathUtils.clamp(diff, -T.turnSpeed * dt, T.turnSpeed * dt);
  }

  // Is a spot on the ground inside a wall, the antenna, the gate (anything he can't walk through)?
  blockedAt(x, z) {
    const r = 0.3;
    for (const b of this.colliders) {
      if (b.min.y > 0.6 || b.max.y < 0.6) continue;       // roofs / floors / low slabs aren't in his way
      if (x > b.min.x - r && x < b.max.x + r && z > b.min.z - r && z < b.max.z + r) return true;
    }
    return false;
  }

  // Walk towards a point, never into a wall: he slides along it, or stops (this.blocked tells
  // the caller, so the loop can pick another corner instead of leaning on the bunker for ever).
  moveTo(point, speed, dt) {
    _v.subVectors(point, this.model.position).setY(0);
    const d = _v.length();
    if (d < 0.05) return 0;
    const step = Math.min(speed * dt, d);
    const pos = this.model.position;
    const dx = (_v.x / d) * step, dz = (_v.z / d) * step;
    this.blocked = false;
    if (!this.blockedAt(pos.x + dx, pos.z + dz)) { pos.x += dx; pos.z += dz; }
    else if (Math.abs(dx) > 1e-4 && !this.blockedAt(pos.x + dx, pos.z)) pos.x += dx;
    else if (Math.abs(dz) > 1e-4 && !this.blockedAt(pos.x, pos.z + dz)) pos.z += dz;
    else this.blocked = true;
    this.faceTo(point, dt);
    return d;
  }

  // Back on the beat after a detour: the nearest corner of the loop he can walk to in a straight line.
  nearestRouteIndex() {
    let best = this.idx, bestD = Infinity;
    this.route.forEach((r, i) => {
      const d = Math.hypot(r.x - this.model.position.x, r.z - this.model.position.z);
      if (d >= bestD) return;
      // Walk the line in 1 m steps: any wall on it rules the corner out.
      const n = Math.ceil(d);
      for (let k = 1; k < n; k++) {
        const t = k / n;
        if (this.blockedAt(this.model.position.x + (r.x - this.model.position.x) * t, this.model.position.z + (r.z - this.model.position.z) * t)) return;
      }
      best = i; bestD = d;
    });
    return best;
  }

  // Is there open air between his eyes and the player? Walls and the fence block sight.
  clearLine(from, to) {
    _v.subVectors(to, from);
    const dist = _v.length();
    _ray.set(from, _v.normalize());
    for (const box of this.colliders) {
      if (_ray.intersectBox(box, _hit) && _hit.distanceTo(from) < dist - 0.1) return false;
    }
    return true;
  }

  // The numbers his eyes work with (detection.js).
  sightOpts(player = {}) {
    return { viewDistance: T.viewDistance, eyeScale: T.coneAngle / EYE.refCone, moveLevel: moveLevelOf(player.moving, player.running) };
  }

  // Degrees between where he looks (he has no swaying beam) and a spot.
  gazeOffset(x, z) {
    const fwd = _fwd.set(0, 0, 1).applyQuaternion(this.model.quaternion);   // the guard model faces +z
    let diff = THREE.MathUtils.radToDeg(Math.atan2(x - this.model.position.x, z - this.model.position.z) - Math.atan2(fwd.x, fwd.z));
    return (((diff + 180) % 360) + 360) % 360 - 180;
  }

  // How many times over his notice threshold a spot is (1 or more = he sees it), before walls are checked.
  // vis: 0..1 how lit you are; his own torch beam lights anything in its cone too (he has no real light, see above).
  sightMarginAt(player, vis = 1, cover = 1, hidden = 0) {
    const dx = player.x - this.model.position.x, dz = player.z - this.model.position.z;
    const dist = Math.hypot(dx, dz);
    const opts = this.sightOpts(player);
    if (dist > opts.viewDistance) return 0;
    const off = this.gazeOffset(player.x, player.z);
    const lit = Math.max(vis, beamStrength(off, T.coneAngle / 2, dist, T.viewDistance));
    return sightMargin(lit * 100, dist, off, opts, cover, hidden);
  }

  // Is a spot in his plain view? (For doors: lit fully.)
  inView(point) { return this.sightMarginAt(point, 1) >= 1; }

  // For the HUD bars (stealthBars.js): where he is, where he looks and how well he sees and hears.
  watcher() {
    const fwd = _fwd.set(0, 0, 1).applyQuaternion(this.model.quaternion);
    return {
      x: this.model.position.x, z: this.model.position.z,
      gazeDeg: THREE.MathUtils.radToDeg(Math.atan2(fwd.x, fwd.z)),
      hearThreshold: hearThreshold(T.hearRunning), viewDistance: T.viewDistance, eyeScale: T.coneAngle / EYE.refCone,
      muffle: (x, z) => this.muffleTo(x, z),
      cover: this.cover ?? 1,
    };
  }

  // Walls between his ears and a spot dull a sound: each box on the line cuts it (two at most count).
  muffleTo(x, z) {
    const from = _eyes.copy(this.model.position).setY(1.5);
    const to = _hit.set(x, 1.5, z);
    let walls = 0;
    _v.subVectors(to, from);
    const dist = _v.length();
    if (dist < 0.1) return 1;
    _ray.set(from, _v.normalize());
    for (const box of this.colliders) {
      if (_ray.intersectBox(box, _doorMid) && _doorMid.distanceTo(from) < dist - 0.1 && ++walls >= 2) break;
    }
    return HEARING.wall ** walls;
  }

  // A noise at `at` (a Vector3 on the ground), heard if within `radius`.
  hear(at, radius) {
    if (this.age < T.arrivalGrace) return;
    if (Math.hypot(at.x - this.model.position.x, at.z - this.model.position.z) > radius) return;
    this.state = 'investigate';
    this.timer = 0;
    this.target.set(at.x, 0, at.z);
  }

  // player: { position (camera), moving, running }
  update(dt, player) {
    this.age += dt;
    this.timer += dt;
    const p = player.position;
    aimBeam(this.model, 0, 0);
    let moving = true;

    if (this.state === 'patrol') {
      if (this.moveTo(this.route[this.idx], T.walkSpeed, dt) < 0.4) this.idx = (this.idx + 1) % this.route.length;
      // Leaning on a wall he can't get round: try the next corner of the loop.
      this.blockedT = this.blocked ? (this.blockedT ?? 0) + dt : 0;
      if (this.blockedT > 1) { this.idx = (this.idx + 1) % this.route.length; this.blockedT = 0; }
      // He hears you as far as you're loud (a sober ear: a walking step carries ~17 m in the open, a crouch ~4 m).
      const level = 100 * (player.noise ?? (player.running ? 1 : 0));
      const thr = hearThreshold(T.hearRunning), flat = Math.hypot(p.x - this.model.position.x, p.z - this.model.position.z);
      if (level > 0 && this.age > T.arrivalGrace && hearingMargin(level, flat, thr) >= 1 && hearingMargin(level, flat, thr, this.muffleTo(p.x, p.z)) >= 1) {
        this.state = 'investigate'; this.timer = 0; this.target.set(p.x, 0, p.z);
      }
    } else { // investigate
      const left = this.moveTo(this.target, T.investigateSpeed, dt);
      moving = left > 0.6 && !this.blocked;
      if (this.timer > T.investigateFor) { this.state = 'patrol'; this.idx = this.nearestRouteIndex(); this.blockedT = 0; }
    }

    // A door he saw shut is open now: someone's been here. He goes to look.
    if (this.state === 'patrol') this.checkDoors();

    // Seeing: your visibility against what his eye needs at that distance and angle, a clear line, and not during the arrival grace.
    const eyes = _hit.copy(this.model.position).setY(1.55).clone();
    const vis = player.vis ?? 1;
    // Which parts of you are in plain sight (head, chest, knees)? Any will do, but fewer is slower.
    const pts = player.points ?? [p];
    const hidden = player.hidden ?? 0;
    let margin = 0;
    if (this.age > T.arrivalGrace && eyeSensitivity(this.gazeOffset(p.x, p.z), T.coneAngle / EYE.refCone, moveLevelOf(player.moving, player.running)) > 0) {
      const hits = pts.map((pt) => this.clearLine(eyes, pt));
      this.cover = hits.some(Boolean) ? coverOfHits(hits) : 1;   // a head alone is a small target (data/stealth.js FIGURE)
      if (hits.some(Boolean)) margin = this.sightMarginAt(p, vis, this.cover, hidden);
    }
    const seen = margin >= 1;
    // The nearer to the threshold, the longer it takes him to be sure it's you.
    this.spot = seen ? Math.min(1, this.spot + dt / T.reactionDelay * fillFactor(margin)) : Math.max(0, this.spot - dt * T.forgetRate);
    if (seen && this.state === 'patrol') { this.state = 'investigate'; this.timer = 0; this.target.set(p.x, 0, p.z); }
    this.onSpot(this.spot);
    if (this.spot >= 1) { this.spot = 0; this.onCaught(); }

    animateGuard(this.model, dt, moving, 1.2);
    this.stride += moving ? dt : 0;
  }

  checkDoors() {
    const eyes = _eyes.copy(this.model.position).setY(1.55);
    for (const d of this.doors) {
      if (eyes.distanceTo(d.at) > DOORS.noticeRange || !this.inView(d.at)) continue;
      // A point just on his side of the doorway: a shut door must not hide itself.
      _doorMid.copy(eyes).sub(d.at).setY(0).normalize().multiplyScalar(0.3).add(d.at).setY(1.2);
      if (!this.clearLine(eyes, _doorMid)) continue;
      const was = this.doorsSeen.get(d);
      this.doorsSeen.set(d, d.open);
      if (was === false && d.open && this.age > T.arrivalGrace) {
        this.state = 'investigate';
        this.timer = 0;
        this.target.set(d.at.x, 0, d.at.z);
        return;
      }
    }
  }

  dispose() {
    this.model.removeFromParent();
  }
}
