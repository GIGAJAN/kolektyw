// The drunk's eye (#322): the one stealth indicator, the same in every raid place, under the crosshair.
// It replaces the two bars HAŁAS / WIDOCZNOŚĆ and reads exactly what they read (levels 1..100 from stealth.js, the
// guard's threshold from detection.js, so the eye and the guards can never disagree):
//   how OPEN the eye is = your visibility against the nearest guard's threshold (a slit when hidden, wide when he would notice you);
//   the veins THROB with your noise, the eye twitches on a loud step, the red lid rims flash above his hearing threshold;
//   an orange rim = "they would notice you now" (the old orange bar); the pupil shrinks in a guard's torch beam;
//   no guard near = a calm, half-shut eye. It also blinks slowly by itself, like someone who has had a few.
// Places tell the eye about their guards with setWatchers(); the depot adds its alarm noise with setAlarmNoise().
// Drawing: eyeDraw.js. Numbers: EYE_HUD in data/stealth.js. Plan: docs/EYE_HUD.md.
import { currentNoise, currentVisibility, currentHidden, currentMoveLevel, currentBeam } from './stealth.js';
import { toLevel, thresholdsFor } from './detection.js';
import { HEARING, EYE_HUD as E } from '../data/stealth.js';
import { drawEye, EYE_W, EYE_H } from './eyeDraw.js';

const watcherSources = new Map(); // key -> () => [{ x, z, gazeDeg, hearThreshold, viewDistance, eyeScale, muffle(x, z) }]
let alarmNoise = 0;               // 0..100: a gunshot or a shout still ringing, so the eye tells one story

/** A place with guards: fn returns its awake guards now (or [] when nobody matters). fn = null removes it. */
export function setWatchers(key, fn) { if (fn) watcherSources.set(key, fn); else watcherSources.delete(key); }
/** The loudness of the alarm still in the air (0..100); the eye shows the louder of this and your own noise. */
export function setAlarmNoise(level) { alarmNoise = level; }

const clamp01 = (v) => Math.max(0, Math.min(1, v));

// How shut the lid is during a blink that began `bt` seconds ago (0 open .. 1 shut). A double blink is two in a row.
function blinkAmount(bt, double) {
  const one = E.blinkClose + E.blinkHold + E.blinkOpen;
  let best = 0;
  for (const start of double ? [0, one + 0.15] : [0]) {
    const l = bt - start;
    let a = 0;
    if (l >= 0 && l < E.blinkClose) a = Math.sin(l / E.blinkClose * Math.PI / 2);
    else if (l >= E.blinkClose && l < E.blinkClose + E.blinkHold) a = 1;
    else if (l >= E.blinkClose + E.blinkHold && l < one) a = 1 - Math.sin((l - E.blinkClose - E.blinkHold) / E.blinkOpen * Math.PI / 2);
    best = Math.max(best, a);
  }
  return best * E.blinkDepth;
}
const blinkLength = (double) => (E.blinkClose + E.blinkHold + E.blinkOpen) * (double ? 2 : 1) + (double ? 0.15 : 0);
const nextBlinkIn = () => E.blinkEvery[0] + Math.random() * (E.blinkEvery[1] - E.blinkEvery[0]);

export function createStealthEye() {
  const canvas = document.createElement('canvas');
  canvas.width = EYE_W; canvas.height = EYE_H;
  canvas.style.cssText = `position:fixed;left:50%;top:calc(50% + ${E.below}px);width:${E.size[0]}px;height:${E.size[1]}px;margin-left:${-E.size[0] / 2}px;`
    + 'z-index:10;display:none;pointer-events:none;image-rendering:pixelated;opacity:' + E.opacityCalm;
  document.body.appendChild(canvas);

  let since = 99, time = 0;           // s since the last redraw; seconds of life
  let open = E.calmOpen, redness = 0; // smoothed, so a tired lid follows the numbers slowly
  let lastNoise = 0, twitch = 0, rimFlash = 0, noiseOver = false;
  let untilBlink = nextBlinkIn(), blinkT = -1, blinkDouble = false, blinkNow = 0;

  // The nearest awake guard within earshot, and the levels at which he would just notice you.
  function nearestThresholds(camera) {
    let best = null, bestD = HEARING.range;
    const px = camera.position.x, pz = camera.position.z;
    for (const fn of watcherSources.values()) {
      for (const w of fn()) {
        const d = Math.hypot(w.x - px, w.z - pz);
        if (d < bestD) { bestD = d; best = w; }
      }
    }
    if (!best) return null;
    const angleOff = (((Math.atan2(px - best.x, pz - best.z) * 180 / Math.PI - best.gazeDeg + 180) % 360) + 360) % 360 - 180;
    return thresholdsFor({ ...best, dist: bestD, angleOff, muffle: best.muffle?.(px, pz) ?? 1 }, { moveLevel: currentMoveLevel(), hidden: currentHidden() });
  }

  return {
    show(v) { canvas.style.display = v ? 'block' : 'none'; },
    update(dt, camera) {
      time += dt; since += dt;
      // The slow drunk blink: the timer only runs while no blink is going on.
      if (blinkT >= 0) {
        blinkT += dt;
        if (blinkT > blinkLength(blinkDouble)) { blinkT = -1; blinkNow = 0; untilBlink = nextBlinkIn(); } else blinkNow = blinkAmount(blinkT, blinkDouble);
      } else if ((untilBlink -= dt) <= 0) { blinkT = 0; blinkDouble = Math.random() < E.blinkDouble; }
      twitch = Math.max(0, twitch - dt); rimFlash = Math.max(0, rimFlash - dt);
      const blinking = blinkT >= 0;
      if (since < E.redrawEvery && !(blinking && since >= 1 / 30)) return; // 10 redraws a second, 30 during a blink
      const step = Math.min(since, 0.25);
      since = 0;

      const t = nearestThresholds(camera);
      const visLevel = toLevel(currentVisibility());
      const noiseLevel = Math.max(toLevel(currentNoise()), Math.min(100, Math.round(alarmNoise)));
      const seen = !!t && visLevel >= t.vis;
      // Above his hearing threshold: the lid rims flash (once per time you cross it).
      const over = !!t && noiseLevel >= t.noise;
      if (over && !noiseOver) rimFlash = E.rimFlash;
      noiseOver = over;
      if (noiseLevel - lastNoise >= E.twitchJump) twitch = E.twitchTime;
      lastNoise = noiseLevel;

      const target = t
        ? E.slitOpen + (1 - E.slitOpen) * Math.pow(clamp01(visLevel / Math.max(t.vis, 1)), E.openCurve) * (seen ? 1 : E.belowTickOpen)
        : E.calmOpen + E.calmOpenLight * visLevel / 100;
      open += (target - open) * Math.min(1, E.openSmooth * step);
      const pulse = (noiseLevel / 100) * (0.5 + 0.5 * Math.sin(time * E.throbSpeed));
      const redTarget = clamp01(visLevel / 100 + (seen ? 0.3 : 0) + pulse * E.veinsNoise);
      redness += (redTarget - redness) * Math.min(1, E.openSmooth * step);
      const beam = clamp01(currentBeam());

      const sway = Math.round(Math.sin(time * E.swaySpeed) * E.swayPx);
      const jitter = Math.floor(time / E.jitterEvery) % E.jitterOneIn === 0 ? 1 : 0;
      drawEye(canvas, {
        open, redness, pulse, rimFlash: rimFlash > 0 ? 1 : 0, seen, blink: blinkNow,
        pupil: E.pupil - 1.5 * visLevel / 100 + (E.pupilBright - (E.pupil - 1.5 * visLevel / 100)) * beam,
        offX: sway + jitter + (twitch > 0 ? 1 : 0),
      });
      canvas.style.opacity = E.opacityCalm + (E.opacitySeen - E.opacityCalm) * (seen ? 1 : clamp01(open - E.calmOpen) * 0.6);
    },
  };
}
