// How a guard notices you: two senses, each a plain number you can read off the HUD bars.
//   HEARING: your noise level (1..100) fades with distance like real sound, and walls muffle it.
//   SIGHT:   your visibility level (1..100) must beat what a human eye needs to pick out a person
//            at that distance and that angle from where he is looking.
// Everything here is a pure function (numbers in, numbers out), shared by the guards (guardAI.js,
// patrolAI.js) and the HUD bars (stealthBars.js), so the bars and the bots can never disagree.
// All tunable numbers: src/data/stealth.js (HEARING, EYE, SPOT, LIGHT) and the guards' own in guards.js.
import { HEARING, EYE, SPOT, LIGHT, FIGURE } from '../data/stealth.js';

const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const lerp = (a, b, t) => a + (b - a) * t;

/** 0..1 (stealth.js numbers) to the 1..100 level shown on the bars. */
export const toLevel = (x01) => Math.max(1, Math.min(100, Math.round(x01 * 100)));

// ---- hearing ---------------------------------------------------------------

/** The loudness at which a guard just hears something: running (100) is heard exactly `hearRunning` m away. */
export const hearThreshold = (hearRunning) => 100 / hearRunning;

/** How loud you arrive at his ears: level / distance (about -6 dB each time the distance doubles). */
export function heardLoudness(noiseLevel, dist, muffle = 1) {
  return (noiseLevel * muffle) / Math.max(HEARING.minDistance, dist);
}

/** 1 or more = he hears you. */
export const hearingMargin = (noiseLevel, dist, threshold, muffle = 1) => heardLoudness(noiseLevel, dist, muffle) / threshold;

/** The noise level that he would just hear from this distance (the tick on the noise bar). */
export const noiseNeeded = (dist, threshold, muffle = 1) => (threshold * Math.max(HEARING.minDistance, dist)) / muffle;

/** Farthest he hears a given level in the open (for tables and tests). */
export const hearingRange = (noiseLevel, threshold, muffle = 1) => (noiseLevel * muffle) / threshold;

// ---- sight -----------------------------------------------------------------

/** 0 = standing still, 1 = walking, 2 = running: movement catches the corner of his eye. */
export const moveLevelOf = (moving, running) => (!moving ? 0 : running ? 2 : 1);

/**
 * How well his eye works at this angle off where he looks (0..1):
 * sharp in the middle (fovea), decent to ~60 degrees, only shapes and movement to ~100, nothing behind.
 * eyeScale: his coneAngle / EYE.refCone (a wide-eyed guard keeps good sight further out).
 * moveLevel: movement in the periphery is noticed more (moveLevelOf).
 */
export function eyeSensitivity(angleOff, eyeScale = 1, moveLevel = 0) {
  const a = Math.abs(angleOff) / eyeScale;
  let s;
  if (a <= EYE.fovea) s = 1;
  else if (a <= EYE.mid) s = lerp(1, EYE.midSens, (a - EYE.fovea) / (EYE.mid - EYE.fovea));
  else if (a <= EYE.edge) s = lerp(EYE.midSens, EYE.edgeSens, (a - EYE.mid) / (EYE.edge - EYE.mid));
  else if (a <= EYE.behind) s = lerp(EYE.edgeSens, 0, (a - EYE.edge) / (EYE.behind - EYE.edge));
  else return 0;
  const periphery = clamp((a - EYE.fovea) / (EYE.mid - EYE.fovea), 0, 1);
  return Math.min(1, s * (1 + EYE.moveBoost[moveLevel] * periphery));
}

/**
 * The visibility level (1..100+) he needs to just notice you; Infinity = impossible (too far, or behind him).
 * A person shrinks with distance, so the need grows with it; a guard with a longer view (viewDistance) needs less.
 * opts: { viewDistance, eyeScale, moveLevel }
 */
export function sightNeeded(dist, angleOff, { viewDistance, eyeScale = 1, moveLevel = 0 }) {
  if (dist > viewDistance) return Infinity;
  const e = eyeSensitivity(angleOff, eyeScale, moveLevel);
  if (e <= 0) return Infinity;
  return Math.max(1, (dist * EYE.perMetre * EYE.refView) / viewDistance) / e;
}

/**
 * How many times over the threshold you are seen (1 or more = he notices you).
 * visLevel: your visibility 0..100 (light x posture); cover 0..1: the share of you he can see past obstacles
 * (head, chest, knees checks); hidden 0..1: lying under a wagon etc.
 */
export function sightMargin(visLevel, dist, angleOff, opts, cover = 1, hidden = 0) {
  const need = sightNeeded(dist, angleOff, opts);
  if (!isFinite(need)) return 0;
  return (visLevel * (1 - SPOT.hiddenCut * hidden) * cover) / need;
}

/** How fast awareness fills for a given margin (0 below the threshold, SPOT.slowFill..1 above). */
export function fillFactor(margin) {
  if (margin < 1) return 0;
  return lerp(SPOT.slowFill, 1, clamp((margin - 1) / (SPOT.fastMargin - 1), 0, 1));
}

/** The share of cover: seeing only your head over a crate is slower than seeing all of you. */
export const coverOf = (clearShare) => 0.35 + 0.65 * clamp(clearShare, 0, 1);

/**
 * Cover from the three body checks (head, chest, knees: playerBody.js order): `hits` = which ones he has a clear line to.
 * Only the head clear (leaning out past a corner, peeking over a crate) = a head alone: FIGURE.headOnly.
 * Anything else = the old share rule. A single-point target (no body list) counts as the whole figure.
 */
export function coverOfHits(hits) {
  if (hits.length >= 3 && hits[0] && !hits[1] && !hits[2]) return FIGURE.headOnly;
  return coverOf(hits.filter(Boolean).length / hits.length);
}

/** Light from a torch beam on a spot: angle off its axis, half-angle of the beam, distance, reach (all in degrees / m). 0..LIGHT.beam. */
export function beamStrength(angle, halfAngle, dist, range) {
  const t = Math.abs(angle) / halfAngle;
  if (t >= 1 || dist > range) return 0;
  const rim = t < 0.55 ? 1 : 1 - (t - 0.55) / 0.45;        // soft edge, like the SpotLight's penumbra
  return LIGHT.beam * rim * (1 - LIGHT.beamFar * (dist / range));
}

/**
 * What the HUD ticks show for one watcher: the noise level and the visibility level at which he
 * would just notice you now (null = out of reach, so no tick).
 * w: { dist, angleOff, hearThreshold, muffle, viewDistance, eyeScale }; me: { moveLevel, hidden }
 */
export function thresholdsFor(w, me) {
  const noise = noiseNeeded(w.dist, w.hearThreshold, w.muffle ?? 1);
  // A watcher with a close-range cone (the railway worker) needs far less light for someone right beside him.
  const close = w.closeRange && w.dist <= w.closeRange && Math.abs(w.angleOff) <= w.closeCone / 2;
  // w.cover: how much of you he saw at his last look (a head alone = FIGURE.headOnly), so the tick moves with what he really uses.
  const need = sightNeeded(w.dist, close ? 0 : w.angleOff, { viewDistance: w.viewDistance, eyeScale: w.eyeScale, moveLevel: me.moveLevel }) / (1 - SPOT.hiddenCut * me.hidden) / (w.cover ?? 1) / (close ? w.closeBoost : 1);
  return { noise: noise <= 100 ? noise : null, vis: need <= 100 ? need : null };
}
