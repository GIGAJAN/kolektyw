// The OKT guard's behaviour. He does not arrest you — he negotiates, and if the
// negotiation goes badly he lets the dog off the lead.
//
// patrol → suspicious → approach → SHAKEDOWN → (paid) bribed
//                                            \ (refused or you run) → release → chase → giveup
//
// Standing still makes you unhearable: freezing is the counter-play to his ears,
// the swaying beam is the counter-play to his eyes, and the dog's nose beats both,
// which is why the dog exists.

import * as THREE from 'three';
import { GUARD_TUNING as T, DOG_TUNING as D, GUARD_LINES, rollGuardName, rollDogName } from '../data/guards.js';
import { createGuard, animateGuard, aimBeam } from './guardModel.js';
import { createDog, animateDog } from './dogModel.js';
import { SPOT } from '../data/stealth.js';
import { CONTROLS } from '../data/controls.js';

const _v = new THREE.Vector3();
const _w = new THREE.Vector3();
const _eye = new THREE.Vector3();
const _ray = new THREE.Ray();
const _hitP = new THREE.Vector3();

function pick(list) {
  return list[Math.floor(Math.random() * list.length)];
}

// Distance along the ground only. The player's position is his eyes, 1.7 m up, while
// the dog runs at ankle height — so a straight 3D distance between them never drops
// below about 1.7 m and the dog could never catch anybody. Always compare on the floor.
function groundDist(a, b) {
  return Math.hypot(a.x - b.x, a.z - b.z);
}

export class GuardPost {
  /**
   * @param {object} o
   * @param {THREE.Scene} o.scene
   * @param {THREE.Vector3[]} o.waypoints  patrol route, at least 2 points
   * @param {number} [o.startIndex]      which waypoint he starts at (default 0)
   * @param {string} o.variant             'kaban' | 'suchar'
   * @param {Function} o.onSay             ({ru, pl, state, name}) => void — subtitles
   * @param {Function} o.onPrompt          (text|null) => void — the bribe prompt
   * @param {Function} o.onCaught          () => void — the dog has you
   * @param {Function} o.onNoise           (amount) => void — feeds the noise meter
   */
  constructor({ scene, waypoints, startIndex = 0, variant = 'kaban', onSay, onPrompt, onCaught, onNoise, blockers = [] }) {
    this.scene = scene;
    this.blockers = blockers; // crates and walls (Box3): they block his eyes, never the dog's nose
    this.waypoints = waypoints;
    this.startIndex = startIndex;
    this.onSay = onSay ?? (() => {});
    this.onPrompt = onPrompt ?? (() => {});
    this.onCaught = onCaught ?? (() => {});
    this.onNoise = onNoise ?? (() => {});

    this.guard = createGuard(variant);
    scene.add(this.guard);

    this.dog = createDog();
    scene.add(this.dog);

    // The lead, drawn as a line between his hand and the dog's collar. It disappears
    // the moment he lets the dog go, which is the clearest possible warning.
    this.leash = new THREE.Line(
      new THREE.BufferGeometry().setFromPoints([new THREE.Vector3(), new THREE.Vector3()]),
      new THREE.LineBasicMaterial({ color: 0x6b6252 }),
    );
    scene.add(this.leash);

    this.lastKnown = new THREE.Vector3();
    this.targetId = null;   // multiplayer: which player he's dealing with (see depot.js)
    this.moving = false;
    this.dogAnim = 'idle';
    this.swayDeg = 0;
    this.reset();
  }

  // --- multiplayer: the host runs him, friends only draw him ---------------

  /** A small picture of him and his dog, sent by the host about 12 times a second. */
  snapshot() {
    const r = (v) => Math.round(v * 100) / 100;
    return {
      s: this.state, t: this.targetId,
      gx: r(this.guard.position.x), gz: r(this.guard.position.z), gr: r(this.guard.rotation.y),
      dx: r(this.dog.position.x), dz: r(this.dog.position.z), dr: r(this.dog.rotation.y),
      dm: this.dogMode, da: this.dogAnim, mv: this.moving, sw: r(this.swayDeg), aw: r(this.awareness),
    };
  }

  /** On a friend's computer: move towards the host's latest picture and animate. */
  applySnapshot(snap, dt) {
    const k = 1 - Math.exp(-12 * dt); // glide, so 12 pictures a second look smooth
    this.guard.position.x += (snap.gx - this.guard.position.x) * k;
    this.guard.position.z += (snap.gz - this.guard.position.z) * k;
    this.guard.rotation.y += Math.atan2(Math.sin(snap.gr - this.guard.rotation.y), Math.cos(snap.gr - this.guard.rotation.y)) * k;
    this.dog.position.x += (snap.dx - this.dog.position.x) * k;
    this.dog.position.z += (snap.dz - this.dog.position.z) * k;
    this.dog.rotation.y += Math.atan2(Math.sin(snap.dr - this.dog.rotation.y), Math.cos(snap.dr - this.dog.rotation.y)) * k;
    if (snap.s !== this.state) this.setState(snap.s); // the music listens for this
    this.targetId = snap.t;
    this.awareness = snap.aw ?? 0;
    this.dogMode = snap.dm;
    this.moving = snap.mv;
    this.leash.visible = snap.dm === 'leashed';
    aimBeam(this.guard, snap.sw, this.state === 'drink' ? 52 : 0);
    animateGuard(this.guard, dt, snap.mv, this.state === 'chase' ? 1.8 : 1);
    animateDog(this.dog, dt, snap.da);
    this.updateLeash();
  }

  /**
   * Puts the pair back to how they are at the start of a raid: the guard at the start
   * of his route (far from where you arrive), patrolling, the dog on its lead, a new
   * name, and a fresh arrival grace period. The depot is built only once, so without
   * this the 2nd raid would carry on from wherever the 1st one ended.
   */
  reset() {
    const wps = this.waypoints;
    this.wpIndex = (this.startIndex + 1) % wps.length; // he walks away from where he starts
    this.age = 0; // seconds since he spawned, for the arrival grace period

    this.name = rollGuardName();
    this.dogName = rollDogName();

    this.guard.position.copy(wps[this.startIndex]);
    // Face the way he is about to walk (the meshes face -z).
    this.guard.rotation.y = Math.atan2(
      wps[this.wpIndex].x - wps[this.startIndex].x,
      wps[this.wpIndex].z - wps[this.startIndex].z,
    ) + Math.PI;

    this.dog.position.copy(wps[this.startIndex]).add(new THREE.Vector3(0.8, 0, 0.8));
    this.dog.rotation.y = 0;

    this.state = 'patrol';
    this.timer = 0;
    this.swayT = Math.random() * T.coneSwayPeriod;
    this.sayTimer = 0;
    this.nextDrink = THREE.MathUtils.randFloat(T.drinkEvery[0], T.drinkEvery[1]);
    this.sinceDrink = 0;
    this.lastKnown.set(0, 0, 0);
    this.awareness = 0; // 0..1: how sure he is that someone's there (1 = he's seen you)
    this.paid = false;
    this.onPrompt(null); // no bribe prompt left over from the last raid

    this.dogMode = 'leashed';      // 'leashed' | 'loose' | 'distracted' | 'returning'
    this.dogTimer = 0;
    this.sausage = null;
    this.leash.visible = true;
    this.updateLeash();
  }

  say(key) {
    const line = pick(GUARD_LINES[key]);
    if (line) this.onSay({ ...line, state: key, name: this.name, dog: this.dogName });
  }

  setState(next) {
    this.state = next;
    window.dispatchEvent(new CustomEvent('raid:guard', { detail: { id: this, state: next } })); // the score listens (audio/music.js)
    this.timer = 0;
    this.sayTimer = 0;
  }

  /** The player hands over the money. */
  pay() {
    if (this.state !== 'shakedown') return false;
    this.paid = true;
    this.onPrompt(null);
    this.say('bribed');
    this.setState('bribed');
    return true;
  }

  /** Throw a sausage at a point on the ground to pull the dog off your scent. */
  throwSausage(point) {
    this.sausage = point.clone();
    this.dogMode = 'distracted';
    this.dogTimer = 0;
  }

  // --- senses -------------------------------------------------------------

  // He can see you if you're in his beam, close enough for how lit you are, and nothing's in between.
  sees(dist, toPlayer, swayDeg, player = {}) {
    const vis = player.vis ?? 1;
    const close = SPOT.minRange * (1 - SPOT.hiddenCut * (player.hidden ?? 0)); // lying under a wagon: not even up close
    const range = T.viewDistance * (close + (1 - SPOT.minRange) * vis); // in the dark only up close
    if (this.state === 'drink' || dist > range) return false;
    // Which parts of you can he see? Head, chest, knees: behind a crate maybe only your head sticks out.
    const points = player.points ?? [player.position];
    let clear = 0;
    for (const pt of points) if (this.clearLine(pt)) clear++;
    this.seenShare = clear / points.length;
    if (clear === 0) return false;
    _w.set(0, 0, -1).applyQuaternion(this.guard.quaternion);
    const fwd = Math.atan2(_w.x, _w.z);
    const ang = Math.atan2(toPlayer.x, toPlayer.z);
    let diff = THREE.MathUtils.radToDeg(ang - fwd);
    diff = (((diff + 180) % 360) + 360) % 360 - 180;
    // The beam sways, so whether he is looking at you depends on the moment.
    return Math.abs(diff - swayDeg) < T.coneAngle / 2;
  }

  // How loud you are (stealth.js: crouching ~0.1, walking 0.5, running or landing 1) sets how far he hears you.
  hears(dist, player) {
    const noise = player.noise ?? (!player.moving ? 0 : player.running ? 1 : T.hearWalking / T.hearRunning);
    return noise > 0 && dist < T.hearRunning * noise; // freeze and he cannot hear you
  }

  // Is there open air between his eyes and you? Crates and walls block it.
  clearLine(target) {
    if (!target || this.blockers.length === 0) return true;
    _eye.copy(this.guard.position).setY(1.6);
    _w.copy(target).sub(_eye);
    const dist = _w.length();
    _ray.set(_eye, _w.normalize());
    for (const box of this.blockers) {
      if (box.containsPoint(_eye)) continue;
      if (_ray.intersectBox(box, _hitP) && _hitP.distanceTo(_eye) < dist - 0.3) return false;
    }
    return true;
  }

  // Seeing you fills his awareness, faster the more lit you are; losing you drains it.
  watch(seen, player, dt, faster = 1) {
    // Only your head showing? He's slower to be sure.
    const share = 0.35 + 0.65 * (this.seenShare ?? 1);
    if (seen) this.awareness = Math.min(1, this.awareness + dt * SPOT.rate * faster * share * Math.max(0.15, player.vis ?? 1));
    else this.awareness = Math.max(0, this.awareness - dt * SPOT.forget);
  }

  dogSmells(player) {
    if (this.dogMode === 'distracted') return false;
    return groundDist(this.dog.position, player.position) < D.smellRadius;
  }

  // --- movement -----------------------------------------------------------

  moveToward(target, speed, dt) {
    _v.subVectors(target, this.guard.position);
    _v.y = 0;
    const d = _v.length();
    if (d < 0.05) return 0;
    _v.normalize();
    this.guard.position.addScaledVector(_v, Math.min(speed * dt, d));
    this.faceDirection(_v, dt);
    return d;
  }

  faceDirection(dir, dt) {
    const want = Math.atan2(dir.x, dir.z) + Math.PI;   // meshes face -z
    let diff = want - this.guard.rotation.y;
    diff = (((diff + Math.PI) % (Math.PI * 2)) + Math.PI * 2) % (Math.PI * 2) - Math.PI;
    this.guard.rotation.y += THREE.MathUtils.clamp(diff, -T.turnSpeed * dt, T.turnSpeed * dt);
  }

  // --- the loop -----------------------------------------------------------

  update(dt, player) {
    this.timer += dt;
    this.sayTimer += dt;
    this.swayT += dt;
    this.sinceDrink += dt;
    this.age += dt;

    _v.subVectors(player.position, this.guard.position);
    _v.y = 0;
    const dist = _v.length();
    const toPlayer = _v.clone().normalize();

    const swayDeg = Math.sin((this.swayT / T.coneSwayPeriod) * Math.PI * 2) * T.coneSway;
    this.swayDeg = swayDeg;
    this.targetId = player.id ?? null;
    if (['approach', 'shakedown', 'release', 'chase'].includes(this.state)) this.awareness = 1;
    else if (['drink', 'bribed', 'giveup'].includes(this.state)) this.awareness = Math.max(0, this.awareness - dt * SPOT.forget);
    aimBeam(this.guard, swayDeg, this.state === 'drink' ? 52 : 0);

    let moving = false;

    switch (this.state) {
      case 'patrol': {
        const wp = this.waypoints[this.wpIndex];
        const left = this.moveToward(wp, T.walkSpeed, dt);
        moving = true;
        if (left < 0.3) this.wpIndex = (this.wpIndex + 1) % this.waypoints.length;
        if (this.sayTimer > 12) { this.say('patrol'); this.sayTimer = 0; }

        if (this.sinceDrink > this.nextDrink) {
          this.say('drink');
          this.setState('drink');
          break;
        }
        // Nobody notices you in the first seconds: you arrive unseen and have time to listen.
        // Seeing takes a moment (awareness fills up); hearing you or the dog's nose is instant suspicion.
        const grace = this.age <= T.arrivalGrace;
        this.watch(!grace && this.sees(dist, toPlayer, swayDeg, player), player, dt);
        const alert = !grace && (this.awareness >= 0.5 || this.hears(dist, player) || this.dogSmells(player));
        if (alert) {
          this.lastKnown.copy(player.position);
          this.say('suspicious');
          this.setState('suspicious');
        }
        break;
      }

      case 'drink': {
        // Beam on the ground, eyes on the bottle. This is the player's free window.
        if (this.timer > T.drinkFor) {
          this.sinceDrink = 0;
          this.nextDrink = THREE.MathUtils.randFloat(T.drinkEvery[0], T.drinkEvery[1]);
          this.setState('patrol');
        }
        break;
      }

      case 'suspicious': {
        this.faceDirection(_v.subVectors(this.lastKnown, this.guard.position).setY(0).normalize(), dt);
        if (this.sayTimer > 2.2) { this.say('suspicious'); this.sayTimer = 0; }
        // He needs a real sighting to commit — hearing alone only makes him shout.
        this.watch(this.sees(dist, toPlayer, swayDeg, player), player, dt, 1.5);
        if (this.awareness >= 1 && this.timer > T.reactionDelay) {
          this.say('approach');
          this.onNoise(T.noiseOnShout);
          this.setState('approach');
        } else if (this.timer > T.suspiciousFor) {
          this.setState('patrol');
        }
        break;
      }

      case 'approach': {
        this.moveToward(player.position, T.walkSpeed * 1.5, dt);
        moving = true;
        if (this.sayTimer > 3) { this.say('approach'); this.sayTimer = 0; }
        if (dist < T.shakedownRange) {
          this.say('shakedown');
          this.setState('shakedown');
        } else if (dist > T.viewDistance * 1.3) {
          this.say('giveup');
          this.setState('giveup');
        }
        break;
      }

      case 'shakedown': {
        // He blocks your way and names his price. He would much rather be paid than
        // fill in a form, and he says so.
        this.faceDirection(toPlayer, dt);
        this.onPrompt(`${CONTROLS.use.label} — zapłać ${T.bribePrice}   ·   ${this.name.formal} czeka`);
        if (this.sayTimer > 2.6) { this.say('shakedown'); this.sayTimer = 0; }

        if (dist > T.escapeRange || this.timer > T.shakedownPatience) {
          this.onPrompt(null);
          this.say('release');
          this.onNoise(T.noiseOnShout);
          this.setState('release');
        }
        break;
      }

      case 'release': {
        // «Шарик! Взять!» — the lead comes off.
        if (this.dogMode === 'leashed') {
          this.dogMode = 'loose';
          this.dogTimer = 0;
          this.leash.visible = false;
        }
        if (this.timer > 0.6) this.setState('chase');
        break;
      }

      case 'chase': {
        this.moveToward(player.position, T.chaseSpeed, dt);
        moving = true;
        if (this.sayTimer > 2.4) { this.say('chase'); this.sayTimer = 0; }
        if (this.timer > T.chaseMaxTime) {                 // his knee and his lungs give out
          this.say('giveup');
          this.setState('giveup');
        }
        break;
      }

      case 'giveup': {
        if (this.dogMode === 'loose') this.dogMode = 'returning';
        if (this.timer > T.giveUpFor) this.setState('patrol');
        break;
      }

      case 'bribed': {
        // He turns his back on you. As far as he is concerned, nothing happened.
        this.faceDirection(toPlayer.clone().negate(), dt);
        if (this.sayTimer > 3.5) { this.say('bribed'); this.sayTimer = 0; }
        if (this.timer > T.bribedFor) { this.paid = false; this.setState('patrol'); }
        break;
      }
    }

    this.moving = moving;
    animateGuard(this.guard, dt, moving, this.state === 'chase' ? 1.8 : 1);
    this.updateDog(dt, player);
    this.updateLeash();
  }

  updateDog(dt, player) {
    this.dogTimer += dt;
    let mode = 'idle';

    if (this.dogMode === 'leashed') {
      // Heel: a point behind the guard, so the pair reads as one unit.
      _v.set(0, 0, 1).applyQuaternion(this.guard.quaternion).multiplyScalar(D.followDistance);
      const target = _w.copy(this.guard.position).add(_v);
      const d = this.dog.position.distanceTo(target);
      if (d > 0.3) {
        _v.subVectors(target, this.dog.position).setY(0).normalize();
        this.dog.position.addScaledVector(_v, Math.min(D.leashedSpeed * dt, d));
        this.dog.rotation.y = Math.atan2(_v.x, _v.z) + Math.PI;
        mode = 'walk';
      }
      // He has your scent before the man has anything.
      if (this.dogSmells(player) && this.state !== 'drink') mode = 'sniff';
    } else if (this.dogMode === 'loose') {
      const d = groundDist(this.dog.position, player.position);
      if (d < D.catchRange) {
        mode = 'bark';
        this.onCaught();
        this.dogMode = 'returning';
      } else {
        _v.subVectors(player.position, this.dog.position).setY(0).normalize();
        this.dog.position.addScaledVector(_v, D.unleashedSpeed * dt);
        this.dog.rotation.y = Math.atan2(_v.x, _v.z) + Math.PI;
        mode = 'run';
      }
      if (this.dogTimer > D.tireTime) this.dogMode = 'returning';   // he is old
    } else if (this.dogMode === 'distracted') {
      const d = groundDist(this.dog.position, this.sausage);
      if (d > 0.4) {
        _v.subVectors(this.sausage, this.dog.position).setY(0).normalize();
        this.dog.position.addScaledVector(_v, D.unleashedSpeed * 0.8 * dt);
        this.dog.rotation.y = Math.atan2(_v.x, _v.z) + Math.PI;
        mode = 'run';
      } else {
        mode = 'sniff';
      }
      if (this.dogTimer > D.sausageDistract) { this.dogMode = 'returning'; this.sausage = null; }
    } else if (this.dogMode === 'returning') {
      _v.set(0, 0, 1).applyQuaternion(this.guard.quaternion).multiplyScalar(D.followDistance);
      const target = _w.copy(this.guard.position).add(_v);
      const d = this.dog.position.distanceTo(target);
      if (d > 0.4) {
        _v.subVectors(target, this.dog.position).setY(0).normalize();
        this.dog.position.addScaledVector(_v, D.unleashedSpeed * 0.6 * dt);
        this.dog.rotation.y = Math.atan2(_v.x, _v.z) + Math.PI;
        mode = 'run';
      } else {
        this.dogMode = 'leashed';
        this.leash.visible = true;
      }
    }

    this.dogAnim = mode;
    animateDog(this.dog, dt, mode);
  }

  updateLeash() {
    if (!this.leash.visible) return;
    _v.set(-0.34, 0.78, 0.06).applyQuaternion(this.guard.quaternion).add(this.guard.position);
    _w.set(0, 0.46, 0).applyQuaternion(this.dog.quaternion).add(this.dog.position);
    this.leash.geometry.setFromPoints([_v.clone(), _w.clone()]);
  }
}
