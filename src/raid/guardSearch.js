// A guard who lost you does not know where you are: he goes to where he last saw you, then checks a few
// places nearby (wagons first), and may pull you out of a hiding place he opens. Numbers: SEARCH_TUNING.
// guardAI.js calls enterSearch() when the trail goes cold and stepSearch() every frame in the 'search' state.
import * as THREE from 'three';
import { SEARCH_TUNING as ST, DUO_TUNING as DUO } from '../data/guards.js';

const _dir = new THREE.Vector3();
const ground = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
const inBox = (x, z, b) => x > b.x0 - 0.5 && x < b.x1 + 0.5 && z > b.z0 - 0.5 && z < b.z1 + 0.5;

/** Which hiding place is the player's eye in right now (or null)? Depot hiding places carry .inside. */
export function hidingSpotAt(spots, pos) {
  return (spots ?? []).find((s) => s.inside && ground(s.inside, pos) < ST.hideNear) ?? null;
}

/** Up to ST.points places to look, the nearest wagon sides first, then random ground nearby; none inside a nav box. */
export function pickSearchPoints(from, center, spots, nav, interiors = []) {
  // Lost you inside the office, the shed or the hut: that place's rooms, the one you were in first, then the others (officeNav.js, shedNav.js, hutNav.js).
  const inner = interiors.find((n) => n.room.inside(center));
  if (inner) return inner.searchPoints(from, center, ST.points);
  const pts = [];
  // The spot itself first, if he is not already there (he came from far, e.g. from an approach).
  if (ground(from, center) > ST.arrive) pts.push({ x: center.x, z: center.z, spot: null });
  const near = (spots ?? []).filter((s) => s.out && ground(s.out, center) < ST.spotReach).sort((a, b) => ground(a.out, center) - ground(b.out, center));
  for (const s of near) {
    if (pts.length >= ST.points) break;
    pts.push({ x: s.out.x, z: s.out.z, spot: s });
  }
  for (let tries = 0; pts.length < ST.points && tries < 20; tries++) {
    const a = Math.random() * Math.PI * 2;
    const r = ST.randomMin + Math.random() * (ST.randomMax - ST.randomMin);
    const x = center.x + Math.cos(a) * r, z = center.z + Math.sin(a) * r;
    if ((nav ?? []).some((b) => inBox(x, z, b))) continue;
    pts.push({ x, z, spot: null });
  }
  return pts;
}

/** The trail went cold at g.lastKnown: start looking round (state 'search'). */
export function enterSearch(g) {
  g.awareness = Math.min(g.awareness, 0.4);   // he starts unsure, not already "seen"
  g.search = { points: pickSearchPoints(g.guard.position, g.lastKnown, g.searchSpots, g.nav, g.interiors), i: 0, lookT: 0, pointT: 0, base: null, rolled: new Set(), rehearCd: 0 };
  g.setState('search');
}

/** One frame of searching. Returns { moving, pace }. */
export function stepSearch(g, dt, player, dist, toPlayer, swayDeg) {
  const T = g.t;
  if (!g.search) enterSearch(g);
  const S = g.search;
  S.rehearCd -= dt;

  // Eyes: he found you.
  g.watch(g.sees(dist, toPlayer, swayDeg, player), player, dt, ST.watchFaster);
  if (g.awareness >= 1 && g.timer > T.reactionDelay * 0.5) return foundYou(g, player);

  // Ears: a sound sends the search to where it came from (not more often than rehearCd).
  if (S.rehearCd <= 0 && g.hears(dist, player)) {
    S.rehearCd = ST.rehearCd;
    g.lastKnown.copy(player.position);
    S.points = pickSearchPoints(g.guard.position, g.lastKnown, g.searchSpots, g.nav, g.interiors);
    S.i = 0; S.lookT = 0; S.pointT = 0; S.cap = null; S.base = null;
  }

  // Hiding places he is standing at: open each once. You may be caught there.
  for (const spot of g.searchSpots ?? []) {
    if (S.rolled.has(spot) || ground(g.guard.position, spot.out) > ST.openRange || Math.abs(spot.out.y - g.guard.position.y) > 1.5) continue;   // (not a wardrobe on the other storey)
    S.rolled.add(spot);
    if (hidingSpotAt([spot], player.position) && (Math.random() < ST.findChance || (player.noise ?? 0) > 0)) return foundYou(g, player);
  }

  const limit = (g.cordonSearch ? ST.alarmSearchFor : S.points[0]?.room ? ST.officeSearchFor : ST.searchFor) * (g.alarmed ? DUO.alarm.chaseMult : 1);
  const pt = S.points[S.i];
  if (!pt || g.timer > limit) { g.say('giveup'); g.setState('giveup'); return { moving: false, pace: 0 }; }
  if (g.sayTimer > ST.sayEvery) { g.say('search'); g.sayTimer = 0; }

  S.pointT += dt;
  _dir.set(pt.x, pt.y ?? g.guard.position.y, pt.z);   // (an interior's room has its floor's height: upstairs in the office he must take the stairs)
  // He gives up on a spot after 10 s; a long walk through the office (doors to open on the way) gets longer.
  const otherStorey = pt.y != null && Math.abs(pt.y - g.guard.position.y) > 1.2;   // right under / over the spot is not "there"
  if (S.cap == null) S.cap = g.interiors.some((n) => n.room.inside(pt)) ? Math.max(10, 4 + 1.6 * (ground(g.guard.position, pt) + (otherStorey ? 8 : 0)) / (T.walkSpeed * ST.speed)) : 10;
  if ((ground(g.guard.position, pt) > 0.8 || otherStorey) && S.pointT < S.cap) {
    const pace = T.walkSpeed * ST.speed;
    g.moveToward(_dir, pace, dt);
    return { moving: true, pace };
  }
  // At the point (or it is unreachable): stand and turn the head left and right.
  if (S.base === null) S.base = g.guard.rotation.y;   // look round from the way he is facing on arrival
  S.lookT += dt;
  const swing = Math.sin((S.lookT / (pt.lookFor ?? ST.lookFor)) * Math.PI * 2) * THREE.MathUtils.degToRad(ST.lookSwing);
  _dir.set(Math.sin(S.base + swing), 0, Math.cos(S.base + swing));
  g.faceDirection(_dir, dt);
  if (S.lookT > (pt.lookFor ?? ST.lookFor)) { S.i++; S.lookT = 0; S.pointT = 0; S.cap = null; S.base = null; }
  return { moving: false, pace: 0 };
}

function foundYou(g, player) {
  g.overdue = true;
  g.lastKnown.copy(player.position);
  g.say('chase');
  g.setState('chase');
  return { moving: false, pace: 0 };
}
