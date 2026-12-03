// The OKT guard's behaviour. He would much rather be paid than fight — but he will fight.
//
// patrol → suspicious → approach → SHAKEDOWN → (paid) bribed
//                                            \ (no money in time, you are in reach) → BEAT
//                                            \ (you walk off) → release → chase → giveup
// chase → (he reaches you) → BEAT → (you get clear) → chase, or the dog, or giveup
//
// Standing still makes you unhearable: freezing beats his ears, the swaying beam beats
// his eyes, stepping back when the baton goes up beats the baton, and the dog's nose
// beats all of it — which is why the dog exists.

import * as THREE from 'three';
import {
  GUARD_TUNING, GUARD_VARIANT_TUNING, DOG_TUNING as D, GUARD_LINES, rollGuardName, rollDogName,
} from '../data/guards.js';
import { createGuard, animateGuard, aimBeam, setStrikePose } from './guardModel.js';
import { createDog, animateDog } from './dogModel.js';

const _v = new THREE.Vector3();
const _w = new THREE.Vector3();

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
   * @param {string} o.variant             'kaban' | 'suchar' — also picks his speed and blows
   * @param {Function} o.onSay             ({ru, pl, state, name}) => void — subtitles
   * @param {Function} o.onPrompt          (text|null) => void — the bribe prompt
   * @param {Function} o.onCaught          () => void — the dog has you
   * @param {Function} o.onNoise           (amount) => void — feeds the noise meter
   * @param {Function} o.onHit             (damage, fromPosition) => void — a baton blow landed
   */
  constructor({ scene, waypoints, variant = 'kaban', onSay, onPrompt, onCaught, onNoise, onHit }) {
    this.scene = scene;
    this.waypoints = waypoints;
    this.wpIndex = 0;
    this.onSay = onSay ?? (() => {});
    this.onPrompt = onPrompt ?? (() => {});
    this.onCaught = onCaught ?? (() => {});
    this.onNoise = onNoise ?? (() => {});
    this.onHit = onHit ?? (() => {});

    this.variant = variant;
    this.t = { ...GUARD_TUNING, ...(GUARD_VARIANT_TUNING[variant] ?? {}) };

    this.name = rollGuardName();
    this.dogName = rollDogName();

    this.guard = createGuard(variant);
    this.guard.position.copy(waypoints[0]);
    scene.add(this.guard);

    this.dog = createDog();
    this.dog.position.copy(waypoints[0]).add(new THREE.Vector3(-0.6, 0, -1.2));
    scene.add(this.dog);

    // The lead, drawn as a line between the ring on his belt and the dog's collar. It
    // disappears the moment he lets the dog go, which is the clearest possible warning.
    this.leash = new THREE.Line(
      new THREE.BufferGeometry().setFromPoints([new THREE.Vector3(), new THREE.Vector3()]),
      new THREE.LineBasicMaterial({ color: 0x6b6252 }),
    );
    scene.add(this.leash);

    this.state = 'patrol';
    this.timer = 0;
    this.swayT = Math.random() * this.t.coneSwayPeriod;
    this.sayTimer = 0;
    this.nextDrink = THREE.MathUtils.randFloat(this.t.drinkEvery[0], this.t.drinkEvery[1]);
    this.sinceDrink = 0;
    this.lastKnown = new THREE.Vector3();
    this.paid = false;
    this.swing = null;            // { phase: 'windup' | 'strike' | 'recover', t }
    this.pursuit = 0;             // s spent chasing or beating since he last patrolled

    this.dogMode = 'leashed';      // 'leashed' | 'loose' | 'distracted' | 'returning'
    this.dogTimer = 0;
    this.sausage = null;
  }

  say(key) {
    const line = pick(GUARD_LINES[key]);
    if (line) this.onSay({ ...line, state: key, name: this.name, dog: this.dogName });
  }

  setState(next) {
    if ((this.state === 'shakedown' || this.state === 'beat') && next !== this.state) this.onPrompt(null);
    if (next !== 'beat') { this.swing = null; setStrikePose(this.guard, null); }
    if (next === 'patrol') this.pursuit = 0;
    this.state = next;
    this.timer = 0;
    this.sayTimer = 0;
  }

  /** What it costs right now to make him stop, or 0 if he is not taking money. */
  price() {
    if (this.state === 'shakedown') return this.t.bribePrice;
    if (this.state === 'beat') return this.t.beatPrice;
    return 0;
  }

  /** The player hands over the money. */
  pay() {
    if (!this.price()) return false;
    this.paid = true;
    this.say('bribed');
    this.setState('bribed');
    return true;
  }

  /** The player went down under the baton. He is satisfied; back to the rounds. */
  playerDown() {
    this.say('beaten');
    this.setState('giveup');
  }

  /** Throw a sausage at a point on the ground to pull the dog off your scent. */
  throwSausage(point) {
    this.sausage = point.clone();
    this.dogMode = 'distracted';
    this.dogTimer = 0;
  }

  // --- senses -------------------------------------------------------------

  sees(dist, toPlayer, swayDeg) {
    const T = this.t;
    if (this.state === 'drink' || dist > T.viewDistance) return false;
    _w.set(0, 0, 1).applyQuaternion(this.guard.quaternion);        // the model faces +z
    const fwd = Math.atan2(_w.x, _w.z);
    const ang = Math.atan2(toPlayer.x, toPlayer.z);
    let diff = THREE.MathUtils.radToDeg(ang - fwd);
    diff = (((diff + 180) % 360) + 360) % 360 - 180;
    // The beam sways, so whether he is looking at you depends on the moment.
    return Math.abs(diff - swayDeg) < T.coneAngle / 2;
  }

  hears(dist, player) {
    if (!player.moving) return false;                 // freeze and he cannot hear you
    return dist < (player.running ? this.t.hearRunning : this.t.hearWalking);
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
    const want = Math.atan2(dir.x, dir.z);            // the model faces +z
    let diff = want - this.guard.rotation.y;
    diff = (((diff + Math.PI) % (Math.PI * 2)) + Math.PI * 2) % (Math.PI * 2) - Math.PI;
    const turn = this.t.turnSpeed * dt;
    this.guard.rotation.y += THREE.MathUtils.clamp(diff, -turn, turn);
  }

  // --- the baton ------------------------------------------------------------

  /**
   * One blow at a time, telegraphed on purpose: the baton goes up slowly, comes down fast,
   * and only at the bottom of the swing does distance matter. Step back while it is raised
   * and he hits air. Returns true while a swing is in progress.
   */
  updateSwing(dt, dist) {
    const T = this.t;
    if (!this.swing) {
      if (dist > T.hitReach) return false;
      this.swing = { phase: 'windup', t: 0 };
      if (this.sayTimer > 1.6) { this.say('beat'); this.sayTimer = 0; }
    }
    const s = this.swing;
    s.t += dt;
    if (s.phase === 'windup') {
      setStrikePose(this.guard, 'windup', Math.min(1, s.t / T.windup));
      if (s.t >= T.windup) { s.phase = 'strike'; s.t = 0; }
    } else if (s.phase === 'strike') {
      setStrikePose(this.guard, 'strike', Math.min(1, s.t / T.swingTime));
      if (s.t >= T.swingTime) {
        if (dist <= T.hitReach + 0.25) this.onHit(T.hitDamage, this.guard.position);
        s.phase = 'recover';
        s.t = 0;
      }
    } else {
      setStrikePose(this.guard, 'recover', Math.min(1, s.t / T.recoverTime));
      if (s.t >= T.recoverTime) { this.swing = null; setStrikePose(this.guard, null); }
    }
    return true;
  }

  // --- the loop -----------------------------------------------------------

  update(dt, player) {
    const T = this.t;
    this.timer += dt;
    this.sayTimer += dt;
    this.swayT += dt;
    this.sinceDrink += dt;

    _v.subVectors(player.position, this.guard.position);
    _v.y = 0;
    const dist = _v.length();
    const toPlayer = _v.clone().normalize();

    const swayDeg = Math.sin((this.swayT / T.coneSwayPeriod) * Math.PI * 2) * T.coneSway;
    aimBeam(this.guard, swayDeg, this.state === 'drink' ? 52 : 0);

    let moving = false;
    let pace = T.walkSpeed;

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
        if (this.sees(dist, toPlayer, swayDeg) || this.hears(dist, player) || this.dogSmells(player)) {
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
        this.faceDirection(_w.subVectors(this.lastKnown, this.guard.position).setY(0).normalize(), dt);
        if (this.sayTimer > 2.2) { this.say('suspicious'); this.sayTimer = 0; }
        // He needs a real sighting to commit — hearing alone only makes him shout.
        if (this.sees(dist, toPlayer, swayDeg) && this.timer > T.reactionDelay) {
          this.say('approach');
          this.onNoise(T.noiseOnShout);
          this.setState('approach');
        } else if (this.timer > T.suspiciousFor) {
          this.setState('patrol');
        }
        break;
      }

      case 'approach': {
        pace = T.walkSpeed * 1.5;
        this.moveToward(player.position, pace, dt);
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
        this.onPrompt(`E — zapłać ${T.bribePrice}   ·   ${this.name.formal} czeka`);
        if (this.sayTimer > 2.6) { this.say('shakedown'); this.sayTimer = 0; }

        if (dist > T.escapeRange) {
          this.say('release');
          this.onNoise(T.noiseOnShout);
          this.setState('release');
        } else if (this.timer > T.shakedownPatience) {
          // Out of patience. Within arm's reach he takes it out on you himself;
          // further off, the dog does it for him.
          this.onNoise(T.noiseOnShout);
          if (dist <= T.hitReach * 2) {
            this.say('beat');
            this.setState('beat');
          } else {
            this.say('release');
            this.setState('release');
          }
        }
        break;
      }

      case 'beat': {
        this.pursuit += dt;
        this.onPrompt(`E — zapłać ${T.beatPrice}, żeby przestał   ·   teraz drożej`);
        if (this.updateSwing(dt, dist)) {
          this.faceDirection(toPlayer, dt);           // he tracks you through the windup
        } else if (dist > T.hitReach) {
          pace = T.chaseSpeed * 0.9;
          this.moveToward(player.position, pace, dt);
          moving = true;
        }
        if (!this.swing && dist > T.escapeRange * 0.6) {
          // You got clear. Now it's the dog's turn — or his lungs give out.
          if (this.dogMode === 'leashed') {
            this.say('release');
            this.setState('release');
          } else if (this.pursuit > T.chaseMaxTime) {
            this.say('giveup');
            this.setState('giveup');
          } else {
            this.setState('chase');
          }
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
        this.pursuit += dt;
        pace = T.chaseSpeed;
        this.moveToward(player.position, pace, dt);
        moving = true;
        if (this.sayTimer > 2.4) { this.say('chase'); this.sayTimer = 0; }
        if (dist <= T.hitReach) {
          this.setState('beat');
        } else if (this.pursuit > T.chaseMaxTime) {       // his knee and his lungs give out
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

    // Legs keep time with the actual speed, so the quick one visibly scurries.
    animateGuard(this.guard, dt, moving, pace / GUARD_TUNING.walkSpeed);
    this.updateDog(dt, player);
    this.updateLeash();
  }

  // Heel: behind him and to the side the lead is tied on, so the pair reads as one unit.
  heelPoint() {
    _v.set(-0.5, 0, -D.followDistance).applyQuaternion(this.guard.quaternion);
    return _w.copy(this.guard.position).add(_v);
  }

  updateDog(dt, player) {
    this.dogTimer += dt;
    let mode = 'idle';

    if (this.dogMode === 'leashed') {
      const target = this.heelPoint();
      const d = this.dog.position.distanceTo(target);
      if (d > 0.3) {
        _v.subVectors(target, this.dog.position).setY(0).normalize();
        this.dog.position.addScaledVector(_v, Math.min(D.leashedSpeed * dt * 1.4, d));
        this.dog.rotation.y = Math.atan2(_v.x, _v.z) + Math.PI;     // the dog model faces -z
        mode = 'walk';
      }
      // He has your scent before the man has anything.
      if (this.dogSmells(player) && this.state !== 'drink') mode = 'sniff';
      if (this.state === 'beat' || this.state === 'shakedown') mode = 'bark';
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
      const target = this.heelPoint();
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

    animateDog(this.dog, dt, mode);
  }

  updateLeash() {
    if (!this.leash.visible) return;
    this.guard.userData.parts.leashAnchor.getWorldPosition(_v);
    this.dog.userData.parts.headPivot.getWorldPosition(_w);
    _w.y -= 0.06;
    this.leash.geometry.setFromPoints([_v.clone(), _w.clone()]);
  }
}
