// The railway worker's eyes (docs/NPC_RAILWAY_WORKER.md). He does not hunt anyone: he only answers one question,
// "did I SEE the player take something?". Seeing someone walk around is nothing (he is neutral); seeing a pickup
// (or the grinder cutting) makes noticeTheft() return true and B sends him to the guards.
// Same maths as a guard (detection.js sightMargin / eyeSensitivity / coverOf), same clear-line test as GuardPost.clearLine.
import * as THREE from 'three';
import { WORKER_SIGHT as W } from '../data/workerSight.js';
import { EYE } from '../data/stealth.js';
import { sightMargin, eyeSensitivity, fillFactor, coverOfHits, moveLevelOf } from './detection.js';
import { blocksSight } from './navObstacles.js';

const _eye = new THREE.Vector3();
const _to = new THREE.Vector3();
const _fwd = new THREE.Vector3();
const _ray = new THREE.Ray();
const _hit = new THREE.Vector3();
const _feet = new THREE.Vector3();

const norm180 = (d) => ((d + 180) % 360 + 360) % 360 - 180;

/**
 * blockers: array of THREE.Box3 (the depot's crates and so on, as the guards get them); sightBoxes: the depot's
 * big sight blockers (wagons, walls) as given to guards (navObstacles.js). Either may be empty / missing.
 */
export function createWorkerEyes({ blockers = [], sightBoxes = null } = {}) {
  const eyes = {
    awareness: 0,          // 0..1: how sure he is that he is looking at the player (like a guard's awareness)
    cover: 1,              // 1 = he sees all of you, less = only a part (a head alone); read by the HUD tick
    seeMargin: 0,          // >= 1 means the player is bright enough / near enough for him right now
    seeing: false,         // clear view of the player this very frame (awareness may still be building)
    sinceSure: Infinity,   // s since he last was sure (awareness >= sureAt while seeing)
    theftSpot: null,       // THREE.Vector3: where the last seen theft happened (for the guards)
    heardAt: null,         // THREE.Vector3 of the last noise he heard (null = none yet)
    lookToward: null,      // { x, z, t } while he turns to look at a noise (t counts down); B turns his head/body there, never reports because of it
    gazeDeg: 0,
    pending: null,         // { t, at }: a pickup he HEARD close by and has not seen; if he becomes sure of you within W.tookWindow it counts as seen
    lateTheft: false,      // set when that happens; B reads it with takeLateTheft()
    pos: new THREE.Vector3(),
    lastPlayerPos: new THREE.Vector3(),
    busy: false,           // in 'pee' he sees nothing
    _viewDistance: W.viewDistance,
  };

  const clearLine = (from, target) => {
    if (!target) return true;
    if (sightBoxes && blocksSight(from, target, sightBoxes)) return false;
    if (!blockers.query && blockers.length === 0) return true;   // (blockers may be an obstacle grid: obstacleGrid.js)
    _eye.copy(from).setY(from.y + W.eyeHeight);
    _hit.copy(target).sub(_eye);
    const dist = _hit.length();
    _ray.set(_eye, _hit.normalize());
    for (const box of blockers.query ? blockers.query(_eye, target) : blockers) {
      if (box.containsPoint(_eye)) continue;
      const p = _ray.intersectBox(box, _hit);
      if (p && _hit.distanceTo(_eye) < dist - 0.3) return false;
    }
    return true;
  };

  /**
   * Call every frame. workerGroup: his THREE.Group (feet position, model faces +z). workerState: his state name
   * ('pee', 'wander', ...) or an object with .state. player: { position, points, vis (0..1), hidden, moving, running } or null.
   */
  eyes.update = function update(dt, workerGroup, workerState, player, headYaw = 0) {
    const state = typeof workerState === 'string' ? workerState : workerState?.state;
    eyes.busy = state === 'pee';
    eyes.pos.copy(workerGroup.position);
    _fwd.set(0, 0, 1).applyQuaternion(workerGroup.quaternion);
    // His gaze = body facing + how far his head is turned (a glance sideways moves his view cone with it).
    eyes.gazeDeg = THREE.MathUtils.radToDeg(Math.atan2(_fwd.x, _fwd.z) + headYaw);
    if (eyes.lookToward) { eyes.lookToward.t -= dt; if (eyes.lookToward.t <= 0) eyes.lookToward = null; }
    eyes.sinceSure += dt;

    let seen = false;
    eyes.seeMargin = 0;
    if (player?.position && !eyes.busy) {
      eyes.lastPlayerPos.copy(player.position);
      _to.subVectors(player.position, workerGroup.position);
      _to.y = 0;
      const dist = _to.length();
      if (dist <= W.viewDistance) {
        const off = norm180(THREE.MathUtils.radToDeg(Math.atan2(_to.x, _to.z)) - eyes.gazeDeg);
        const opts = { viewDistance: W.viewDistance, eyeScale: W.coneAngle / EYE.refCone, moveLevel: moveLevelOf(player.moving, player.running) };
        // Close by he also notices you at the edge of his view and in the dark (see data/workerSight.js).
        const close = dist <= W.closeRange && Math.abs(off) <= W.closeCone / 2;
        if (close || eyeSensitivity(off, opts.eyeScale, opts.moveLevel) > 0) {
          const points = player.points ?? [player.position];
          const hits = points.map((pt) => clearLine(workerGroup.position, pt));
          eyes.cover = hits.some(Boolean) ? coverOfHits(hits) : 1;   // a head alone is a small target (data/stealth.js FIGURE)
          if (hits.some(Boolean)) {
            eyes.seeMargin = sightMargin((player.vis ?? 1) * 100, dist, close ? 0 : off, opts, eyes.cover, player.hidden ?? 0) * (close ? W.closeBoost : 1);
            seen = eyes.seeMargin >= 1;
          }
        }
      }
    }
    eyes.seeing = seen;
    // Slower than a guard: he needs sureFor seconds at full strength (SPOT.rate is the guards' speed).
    if (seen) eyes.awareness = Math.min(1, eyes.awareness + (dt / W.sureFor) * fillFactor(eyes.seeMargin));
    else eyes.awareness = Math.max(0, eyes.awareness - dt * W.forget);
    if (seen && eyes.awareness >= W.sureAt) {
      eyes.sinceSure = 0;
      if (eyes.pending) { eyes.theftSpot = (eyes.theftSpot ?? new THREE.Vector3()).copy(eyes.pending.at); eyes.pending = null; eyes.lateTheft = true; }
    }
    if (eyes.pending) { eyes.pending.t -= dt; if (eyes.pending.t <= 0) eyes.pending = null; }
  };

  /**
   * The player just took an item (raid:took) or cut with the grinder (raid:noise kind 'grinder'). True if he SAW it:
   * he is sure of the player now, or was within the last W.grace seconds. Remembers where (theftSpot) when true.
   * `at`: optional THREE.Vector3 / {x,y,z} of the theft (defaults to the player's last position he knew).
   */
  eyes.noticeTheft = function noticeTheft(at) {
    if (eyes.busy || eyes.sinceSure > W.grace) return false;
    eyes.theftSpot = (eyes.theftSpot ?? new THREE.Vector3()).copy(at?.x !== undefined ? at : eyes.lastPlayerPos);
    return true;
  };

  /**
   * A pickup he did not see (noticeTheft said no) but may HAVE HEARD: close by, he turns to look there, and if he becomes
   * sure of you within W.tookWindow it counts as seeing the theft. Returns true if he heard it.
   */
  eyes.hearTook = function hearTook(at, scale = 1) {
    if (eyes.busy || !at) return false;
    if (Math.hypot(at.x - eyes.pos.x, at.z - eyes.pos.z) > W.noiseRadius.pickup * W.hearScale * scale) return false;
    eyes.pending = { t: W.tookWindow, at: new THREE.Vector3(at.x, at.y ?? 0, at.z) };
    eyes.lookToward = { x: at.x, z: at.z, t: W.lookFor };
    return true;
  };
  /** True once (then cleared) when a heard pickup turned into a seen one. */
  eyes.takeLateTheft = function takeLateTheft() { const v = eyes.lateTheft; eyes.lateTheft = false; return v; };

  /** A 'raid:noise' event (kind, position of the noise `at`). He only turns to look; this never makes him report. */
  eyes.hearNoise = function hearNoise(kind, at) {
    if (eyes.busy || !at) return false;
    const r = (W.noiseRadius[kind] ?? 0) * W.hearScale;
    _feet.set(at.x, 0, at.z);
    if (Math.hypot(at.x - eyes.pos.x, at.z - eyes.pos.z) > r) return false;
    eyes.heardAt = (eyes.heardAt ?? new THREE.Vector3()).copy(at);
    eyes.lookToward = { x: at.x, z: at.z, t: W.lookFor };
    return true;
  };

  /** For the WIDOCZNOŚĆ bar, same shape as GuardPost.watcher() (guardAI.js:708). hearThreshold 0 / Infinity = deaf, he only watches. */
  eyes.watcher = function watcher() {
    return {
      x: eyes.pos.x, z: eyes.pos.z, gazeDeg: eyes.gazeDeg,
      hearThreshold: Infinity, viewDistance: eyes.busy ? 0 : W.viewDistance, eyeScale: W.coneAngle / EYE.refCone,
      closeRange: W.closeRange, closeCone: W.closeCone, closeBoost: W.closeBoost,   // so the bar's tick matches the close-range rule
      muffle: () => 1,
      cover: eyes.cover,
    };
  };

  return eyes;
}
