// How hard each guard thinks (docs/DEPOT_REBUILD.md section 5). Four levels, by distance to the NEAREST player
// and by what the guard is doing:
//   FULL    close to a player, or he is not just doing his rounds: everything, every frame, exactly as before.
//   SAVING  25 m .. railsFrom: his state machine and walking run every frame; only his looking and listening are
//           refreshed ~10 times a second (guards take turns), and only while nothing at all has been noticed.
//   RAILS   beyond every sense range: he walks his route (same code, so no jump), but does no looking, listening
//           or sniffing, re-plans rarely and skips the body-swing animation.
//   ASLEEP  far beyond that: not updated, not drawn. With `clockRoutes` a guard who is just walking his route is only a
//           POINT that moves along it by the clock (walk speed x time; no model, no sight, no path search), so he keeps
//           "walking" while nobody looks and wakes exactly there, facing along the route. Any other sleeper (on a break,
//           in a pair) is replayed in small hidden steps when he wakes, so he stands exactly where the clock says.
// The limits are not guesses: railsFrom is the longest thing a guard can sense (sight, hearing, noise, shouts, the
// dog's nose) plus a margin, and never less than the fog distance. A guard who is not calm is always FULL.
// When in doubt he thinks MORE: every wrapper below falls back to the real thing if anything looks unexpected.

import { AI_LEVELS } from '../data/aiLevels.js';
import { GUARD_TUNING, GUARD_VARIANT_TUNING, PATROL_TUNING, DOG_TUNING, CALL_TUNING, SPEECH } from '../data/guards.js';
import { beginFrame, endFrame, unlimited } from './pathQueue.js';

export const LEVEL = { FULL: 0, SAVING: 1, RAILS: 2, ASLEEP: 3 };
export const LEVEL_NAMES = ['FULL', 'SAVING', 'RAILS', 'ASLEEP'];

const flat = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);

/** The longest distance at which any guard sense can reach a player, from the real numbers (see the list in the comment). */
export function senseReach(posts = []) {
  const parts = {
    viewDistance: Math.max(GUARD_TUNING.viewDistance, ...Object.values(GUARD_VARIANT_TUNING).map((v) => v.viewDistance ?? 0), PATROL_TUNING.viewDistance, ...posts.map((p) => p.t.viewDistance)),
    hearRunning: Math.max(GUARD_TUNING.hearRunning, ...Object.values(GUARD_VARIANT_TUNING).map((v) => v.hearRunning ?? 0), PATROL_TUNING.hearRunning, ...posts.map((p) => p.t.hearRunning)),
    noiseRadius: Math.max(...Object.values(PATROL_TUNING.noiseRadius), AI_LEVELS.unknownNoiseRadius),
    shouts: Math.max(CALL_TUNING.callRange, SPEECH.shoutRange, GUARD_TUNING.noiseOnShout),
    dog: Math.max(DOG_TUNING.smellRadius, DOG_TUNING.hearRadius, DOG_TUNING.barkNoise),
    beam: GUARD_TUNING.beamRange,
  };
  return { parts, max: Math.max(...Object.values(parts)) };
}

/** Where "on rails" starts: the longest sense + a margin, never closer than the fog. */
export function computeRailsFrom(posts = []) {
  const r = senseReach(posts);
  return { railsFrom: Math.max(AI_LEVELS.railsMin, r.max + AI_LEVELS.railsMargin), ...r };
}

// What a guard may skip (or reuse) in each level: his looks and listens.
const SENSES = ['sees', 'hears', 'dogSmells'];
// Things other code calls on a guard from outside that change what he does at once: he must be fully awake first.
const WAKERS = ['raiseAlarm', 'hearCall', 'reportTheft', 'wakeUp', 'startCordon', 'sendCheck', 'throwSausage', 'sawPlayer', 'flee'];

/**
 * @param {Object} o { posts, debug?: aiDebug, clockRoutes?: boolean (a calm walker who is asleep keeps moving along his route by the clock) }
 * @returns {{ run, noise, reset, railsFrom, level(post), stats }}
 */
export function createAiLevels({ posts, debug = null, clockRoutes = false }) {
  const C = AI_LEVELS;
  const { railsFrom, parts } = computeRailsFrom(posts);
  const asleepFrom = railsFrom + C.asleepExtra;
  const calm = new Set(C.calmStates);
  const info = new Map();   // post -> his own bookkeeping
  let clock = 0;
  let ctx = { players: [], targetFor: null };
  const stats = { catchUps: 0, caughtUpSeconds: 0, forced: 0 };

  posts.forEach((p, i) => info.set(p, { level: LEVEL.FULL, slot: i, cache: {}, hidden: [], skipped: 0, holdUntil: 0, waking: false }));

  // --- looking away: the model is hidden by switching its meshes off (never its lights: that would recompile the shaders) ---
  function setHidden(p, st, on) {
    if (on) {
      st.hidden = [];
      for (const root of [p.guard, p.dog, p.leash]) {
        root.traverse((o) => { if (o.visible && (o.isMesh || o.isLine || o.isPoints || o.isSprite)) { o.visible = false; st.hidden.push(o); } });
      }
    } else {
      for (const o of st.hidden) o.visible = true;
      st.hidden = [];
    }
  }

  // --- ASLEEP, the clock way: the guard is a point on his patrol route (no update, no model) ---
  // Only for a plain walker: patrolling alone (no follower / buddy), not resting. His position keeps moving here, so the level
  // distances (which use guard.position) always see where he REALLY is, and waking him needs no jump.
  const clockWalker = (p) => clockRoutes && p.state === 'patrol' && !p.follow && !p.buddy && !p.rest && !p.cordon && p.waypoints.length >= 2;
  function advanceAlong(p, metres) {
    const wps = p.waypoints, n = wps.length;
    const pos = p.guard.position;
    let idx = p.wpIndex, guard = 0;
    while (metres > 1e-6 && guard++ < n + 2) {
      const wp = wps[idx], dx = wp.x - pos.x, dz = wp.z - pos.z, leg = Math.hypot(dx, dz);
      if (leg > metres) { pos.x += (dx / leg) * metres; pos.z += (dz / leg) * metres; p.guard.rotation.y = Math.atan2(dx, dz); metres = 0; break; }
      pos.x = wp.x; pos.z = wp.z; metres -= leg;
      idx = (idx + 1) % n;
    }
    p.wpIndex = idx;
    const nx = wps[idx].x - pos.x, nz = wps[idx].z - pos.z;
    if (Math.hypot(nx, nz) > 0.01) p.guard.rotation.y = Math.atan2(nx, nz);   // faces along the route
  }
  function clockStep(p, dt) {
    advanceAlong(p, p.t.walkSpeed * dt % Math.max(1, routeLength(p)));
    p.sinceDrink += dt; p.sinceSmoke += dt;   // his breaks come due as ever (he takes one when he wakes, far from any player)
  }
  const routeLength = (p) => { let l = 0; const w = p.waypoints; for (let i = 0; i < w.length; i++) l += flat(w[i], w[(i + 1) % w.length]); return l; };
  // Back on his feet: his boots find the ground (platform, steps), the dog comes to heel.
  function settle(p) {
    p.guard.position.y = p.heightAt(p.guard.position.x, p.guard.position.z, p.guard.position.y);
    p.dog.position.copy(p.heelPoint());
    p.dog.rotation.y = p.guard.rotation.y + Math.PI;
  }

  // --- replaying the time a sleeping guard missed, in small steps, as if he were on rails ---
  // A pair walks together (one trails or waits for the other), so every sleeping mate wakes with him and they are
  // replayed side by side, step by step; else the one who woke first would stand still waiting for a frozen mate.
  const mateOf = (p) => [p.follow, p.buddy, p.partner].filter((q) => q && info.has(q));
  function sleepingGroup(p) {
    const seen = new Set([p]), todo = [p];
    while (todo.length) for (const m of mateOf(todo.pop())) if (!seen.has(m) && info.get(m).level === LEVEL.ASLEEP) { seen.add(m); todo.push(m); }
    return [...seen];
  }
  function wakeUpAll(p) {
    const group = sleepingGroup(p);
    for (const q of group) {
      const st = info.get(q);
      if (st.clock) { st.clock = false; st.skipped = 0; settle(q); }   // he has been walking by the clock: nothing to replay
      setHidden(q, st, false);   // shown first, so his own code may change what is visible while he catches up
      st.waking = true;
      st.level = q.aiLevel = LEVEL.RAILS;
      q.repathScale = C.repathSlowdown;
    }
    if (ctx.targetFor && ctx.players.length) {
      const left = new Map(group.map((q) => [q, info.get(q).skipped]));
      const longest = Math.max(...left.values());
      if (longest > 1e-3) {
        const step = Math.max(C.catchUpStep, longest / C.catchUpMaxSteps);
        stats.catchUps++; stats.caughtUpSeconds += longest;
        unlimited(() => {
          for (let more = true; more;) {
            more = false;
            for (const q of group) {
              const l = left.get(q);
              if (l <= 1e-6) continue;
              const d = Math.min(step, l);
              q.update(d, ctx.targetFor(q, ctx.players));
              left.set(q, l - d);
              more = true;
            }
          }
        });
      }
    }
    for (const q of group) { const st = info.get(q); st.skipped = 0; st.waking = false; }
  }

  function setLevel(p, st, lvl) {
    if (lvl === st.level) return;
    if (st.level === LEVEL.ASLEEP) wakeUpAll(p);
    st.level = p.aiLevel = lvl;
    p.repathScale = lvl >= LEVEL.RAILS ? C.repathSlowdown : 1;
    st.cache = {};
    if (lvl === LEVEL.ASLEEP) { st.skipped = 0; st.clock = clockWalker(p); setHidden(p, st, true); }
  }

  /** Think at full speed from this moment (and keep doing so for `hold` seconds). A sleeper is caught up first. */
  function forceFull(p, hold = 0) {
    const st = info.get(p);
    if (!st) return;
    if (hold) st.holdUntil = Math.max(st.holdUntil, clock + hold);
    if (st.waking || st.level === LEVEL.FULL) return;
    stats.forced++;
    setLevel(p, st, LEVEL.FULL);
  }

  // --- which level does he want? ---
  const isCalm = (p) => calm.has(p.state) && !p.alarmed && !p.cordon && p.awareness === 0 && p.dogMode !== 'loose' && !p.isHostile() && !p.swing && !p.shielded?.();
  // The level of a distance. `grow` pushes every border outward (used to leave a level only when clearly beyond it).
  const band = (d, grow) => (d <= C.fullWithin + grow ? LEVEL.FULL : d <= railsFrom + grow ? LEVEL.SAVING : d <= asleepFrom + grow ? LEVEL.RAILS : LEVEL.ASLEEP);
  function wanted(p, st, d) {
    if (!isCalm(p) || clock < st.holdUntil) return LEVEL.FULL;
    const near = band(d, 0), lazy = band(d, C.hysteresis);
    if (near < st.level) return near;        // closer than a border: more thinking at once
    if (st.level < lazy) return lazy;        // clearly beyond it: allowed to think less
    return st.level;
  }

  // --- the senses: wrap sees / hears / dogSmells so a lazy guard reuses or skips them ---
  const playerOf = { sees: (a) => a[3], hears: (a) => a[1], dogSmells: (a) => a[0] };
  function wrapSenses(p, st) {
    const proto = Object.getPrototypeOf(p);
    for (const name of SENSES) {
      const real = proto[name];
      const who = playerOf[name];
      p[name] = function (...args) {
        const lvl = this.aiLevel;
        if (lvl === LEVEL.FULL) return real.apply(this, args);
        const pl = who(args) ?? {};
        // Beyond railsFrom nothing can be seen, heard or smelled: say so without looking. (A guard who is closer than
        // that for any reason falls through to the real thing.)
        if (lvl >= LEVEL.RAILS) {
          const d = name === 'dogSmells' ? (pl.position ? flat(pl.position, this.guard.position) : 0) : args[0];
          if (d >= railsFrom) { if (name === 'sees') this.seeMargin = 0; return false; }
          return real.apply(this, args);
        }
        // SAVING: reuse a "nothing" answer for savingEvery seconds, unless something got more noticeable or came closer.
        const c = st.cache[name], d = name === 'dogSmells' ? 0 : args[0];
        const vis = pl.vis ?? 1, noise = pl.noise ?? -1;
        if (c && c.state === this.state && this.age >= c.t && this.age - c.t < C.savingEvery && !c.value
          && vis <= c.vis + 1e-6 && noise <= c.noise + 1e-6 && !!pl.moving === c.moving && !!pl.running === c.running && d > c.dist - 1.5) {
          if (name === 'sees') { this.seeMargin = c.seeMargin; this.cover = c.cover; this.seenShare = c.seenShare; }
          return false;
        }
        const value = real.apply(this, args);
        // The first look of each sense starts on this guard's own frame offset, so guards do not all think on the same frame.
        const phase = c ? 0 : (st.slot % C.staggerSlots) * (C.savingEvery / C.staggerSlots);
        st.cache[name] = { t: this.age - phase, value, state: this.state, vis, noise, moving: !!pl.moving, running: !!pl.running, dist: d,
          seeMargin: this.seeMargin, cover: this.cover, seenShare: this.seenShare };
        return value;
      };
    }
    // Anything that makes him not calm (a new state, a shout, an alarm...) wakes him up at once.
    const setState = proto.setState;
    p.setState = function (next, quiet) { if (!calm.has(next)) forceFull(this); return setState.call(this, next, quiet); };
    for (const name of WAKERS) {
      const real = proto[name];
      p[name] = function (...args) { forceFull(this, C.holdAfterNoise); return real.apply(this, args); };
    }
  }
  posts.forEach((p) => wrapSenses(p, info.get(p)));

  // --- the frame ---
  const nearest = (p, players) => { let d = Infinity; for (const pl of players) d = Math.min(d, flat(pl.position, p.guard.position)); return d; };
  const wish = new Array(posts.length).fill(0);
  /** Update every guard once. `targetFor(post, players)` picks the player he deals with (depot.js). */
  function run(dt, players, targetFor) {
    ctx = { players, targetFor };
    clock += dt;
    beginFrame();
    posts.forEach((p, i) => { const st = info.get(p); wish[i] = wanted(p, st, nearest(p, players)); });
    // A pair thinks alike: the lazy one must not wait for a mate who is further along (or leave him behind).
    for (let pass = 0; pass < 2; pass++) {
      posts.forEach((p, i) => {
        for (const mate of [p.follow, p.buddy, p.partner]) { const j = mate ? posts.indexOf(mate) : -1; if (j >= 0 && wish[j] < wish[i]) wish[i] = wish[j]; }
      });
    }
    posts.forEach((p, i) => {
      const st = info.get(p);
      // (a mate's update may just have woken him: a guard who is no longer calm is FULL whatever was wished)
      const lvl = isCalm(p) && clock >= st.holdUntil ? wish[i] : LEVEL.FULL;
      setLevel(p, st, lvl);
      if (st.level === LEVEL.ASLEEP) { if (st.clock) clockStep(p, dt); else st.skipped += dt; }
      else p.update(dt, targetFor(p, players));
      debug?.mark(p, st.level);
    });
    endFrame();
  }

  /** A 'raid:noise' event: every guard within its radius thinks at full speed at once (the guards do not poll for it). */
  function noise(kind, at) {
    if (!at) return;
    const r = PATROL_TUNING.noiseRadius[kind] ?? C.unknownNoiseRadius;
    for (const p of posts) if (flat(p.guard.position, at) <= r) forceFull(p, C.holdAfterNoise);
  }

  /** A new raid / the depot emptied: everybody awake, shown, thinking fully. */
  function reset() {
    for (const p of posts) {
      const st = info.get(p);
      if (st.level === LEVEL.ASLEEP) setHidden(p, st, false);
      st.level = p.aiLevel = LEVEL.FULL; p.repathScale = 1; st.cache = {}; st.skipped = 0; st.holdUntil = 0; st.waking = false; st.clock = false;
    }
  }

  debug?.log(`levels: full < ${C.fullWithin} m, saving < ${railsFrom} m, on rails < ${asleepFrom} m, asleep beyond. railsFrom = ${railsFrom} m, the longest sense reach ${JSON.stringify(parts)} + ${C.railsMargin} m margin (min ${C.railsMin} m)`);
  return { run, noise, reset, forceFull, railsFrom, asleepFrom, level: (p) => info.get(p).level, stats };
}
