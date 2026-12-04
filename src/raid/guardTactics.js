// Two guards on your trail work as a team. Numbers: TACTICS_TUNING (src/data/guards.js).
//  - Door watch: you vanish into the office / goods shed / hut. One guard goes in and searches (guardSearch.js),
//    the other stands outside the door facing it, and chases the moment you step out.
//  - Cut-off: outdoors, the guard farther from you runs to a point between you and your car instead of at you.
// guardAI.js calls enterSearchOrWatch() where it used to call enterSearch(), stepDoorWatch() in the 'doorwatch'
// state, and cutOffGoal() from flankGoal().
import * as THREE from 'three';
import { TACTICS_TUNING as TT, SEARCH_TUNING as ST, CALL_TUNING as CALL, DUO_TUNING as DUO } from '../data/guards.js';
import { enterSearch } from './guardSearch.js';

const ground = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
const _cut = new THREE.Vector3();

/** Is this guard in (or hunting inside) that building: his feet or his last-known spot are in its room. */
const inBuilding = (q, nav) => nav.room.inside(q.guard.position) || nav.room.inside(q.lastKnown);

/** The trail went cold: search, or (the building's door is better watched by one of two) stand outside it. */
export function enterSearchOrWatch(g) {
  const nav = g.interiors?.find((n) => n.room.inside(g.lastKnown));
  if (nav && nav.room.door?.in && nav.room.door?.out && g.crew && shouldWatch(g, nav)) enterWatch(g, nav);
  else enterSearch(g);
}

/** One door-watcher per building. A mate already searching it: I watch. Both hunting: the one farther from the door watches. */
function shouldWatch(g, nav) {
  const door = nav.room.door.out;
  let searching = false, hunter = null;
  for (const q of g.crew) {
    if (q === g) continue;
    if (q.state === 'doorwatch' && q.doorwatch?.nav === nav) return false;
    if (q.state === 'search' && inBuilding(q, nav)) searching = true;
    else if ((q.pursuing() || q.state === 'assist') && ground(q.guard.position, g.guard.position) <= CALL.flankPartnerRange) hunter = q;
  }
  if (searching) return true;
  return !!hunter && ground(g.guard.position, door) > ground(hunter.guard.position, door);
}

function enterWatch(g, nav) {
  const { in: inn, out } = nav.room.door;
  // Outward = from the doorway's inside point to its outside point (the shed's door faces the dock, the hut's the yard).
  const dir = new THREE.Vector3(out.x - inn.x, 0, out.z - inn.z).normalize();
  g.doorwatch = {
    nav,
    point: new THREE.Vector3(out.x + dir.x * TT.doorWatchDist, out.y, out.z + dir.z * TT.doorWatchDist),
    face: dir.clone().negate(),   // he looks back at the door
    waited: 0,                    // s he has stood at his post
  };
  g.awareness = Math.min(g.awareness, 0.4);
  g.say('doorwatch');
  g.setState('doorwatch');
}

/** One frame at the door. Returns { moving, pace }. */
export function stepDoorWatch(g, dt, player, dist, toPlayer, swayDeg) {
  const W = g.doorwatch;
  const idle = { moving: false, pace: 0 };
  if (!W) { g.setState('patrol'); return idle; }

  // Eyes: you stepped out (or he just sees you): he is on you at once.
  g.watch(g.sees(dist, toPlayer, swayDeg, player), player, dt, TT.doorWatchSeeBoost);
  if (g.awareness >= 1) {
    g.overdue = true;
    g.lastKnown.copy(player.position);
    g.say('chase');
    g.setState('chase');
    return idle;
  }

  // Done when the mate inside stops searching, or the time is up.
  const mateInside = g.crew.some((q) => q !== g && q.state === 'search' && inBuilding(q, W.nav));
  const limit = TT.doorWatchFor * (g.alarmed ? DUO.alarm.chaseMult : 1);
  if (g.timer > limit || (!mateInside && (W.waited > TT.doorWatchGrace || g.timer > TT.doorWatchGrace * 2))) {
    g.say('giveup');
    g.setState('giveup');
    return idle;
  }

  // Walk to the post (he gives up on it after 12 s: unreachable), then stand facing the door.
  if (ground(g.guard.position, W.point) > 0.6 && g.timer < 12 && W.waited === 0) {
    const pace = g.t.walkSpeed * ST.speed;
    g.moveToward(W.point, pace, dt);
    return { moving: true, pace };
  }
  W.waited += dt;
  g.faceDirection(W.face, dt);
  return idle;
}

/**
 * Chasing with a partner who is nearer to you than he is, you heading for your car: a point on the line from you
 * to the car (TT.cutAhead m ahead of you, never closer than TT.carClear to the car) instead of a way at you.
 * Null = no cut-off, use the normal flank / straight run. g.exitAt is the car (depot.js); maps without it skip this.
 */
export function cutOffGoal(g, target) {
  const car = g.exitAt;
  if (!car || !['chase', 'approach'].includes(g.state) || g.lostT >= ST.trackFor) return null;   // only while he still tracks you
  const toCar = ground(target, car);
  const mine = ground(g.guard.position, target);
  if (toCar <= TT.cutMinDist || mine <= CALL.flankNearTo) return null;
  const partner = (g.crew ?? []).some((q) => q !== g && q.pursuing() && ground(q.guard.position, g.guard.position) <= CALL.flankPartnerRange
    && ground(q.guard.position, target) < mine);
  if (!partner) return null;
  const t = Math.min(TT.cutAhead, toCar - TT.carClear);
  _cut.set(target.x + ((car.x - target.x) / toCar) * t, target.y, target.z + ((car.z - target.z) / toCar) * t);
  if (g.age - g.cutSayAt > 20) { g.cutSayAt = g.age; g.say('cutoff'); }
  return _cut;
}
