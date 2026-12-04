// A speech bubble above a guard's head: his Russian line, the Polish one under it,
// for a few seconds. It always faces you, gets smaller with distance and is hidden
// behind walls like anything else. Shouts (chasing, letting the dog go) are orange.
import * as THREE from 'three';
import { SPEECH } from '../data/guards.js';

const SHOUTS = new Set(['summonStart', 'summon', 'summonLate', 'beat', 'release', 'chase']);
const SHOW_FOR = 3.2;    // seconds on screen
const FADE = 0.6;        // seconds of fading at the end
// Tunables for the pop-in and the distance look.
const POP_DISTANCE = 8;    // metres: closer than this when he starts a line = bubble pops in
const POP_TIME = 0.2;      // seconds of the quick scale-up
const POP_START = 0.4;     // scale at the start of the pop
const POP_OVERSHOOT = 1.2; // small overshoot (1.7 would be a big bounce)
const FAR_OPACITY = 0.7;   // opacity near the end of the speech range (it then fades out to nothing)
const FADE_FROM = 6;       // metres: normal size up to here (never beyond 40% of a short range)
const FAR_SCALE = 1.4;     // size multiplier at the end of the range so it never shrinks to a speck

// How far a line carries: talk ~10 m, a shout ~20 m (data/guards.js SPEECH). Beyond it: no bubble, no subtitle.
export const speechRange = (state) => (SHOUTS.has(state) ? SPEECH.shoutRange : SPEECH.talkRange);
// Is a listener this many metres away inside the range of the line (its `state`)?
export const canHearLine = (line, dist) => dist <= speechRange(line?.state);

export function createSpeechBubble(head) {
  const canvas = document.createElement('canvas');
  canvas.width = 512; canvas.height = 128;
  const tex = new THREE.CanvasTexture(canvas);
  const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map: tex, transparent: true, depthWrite: false, opacity: 0 }));
  sprite.scale.set(3.2, 0.8, 1); // big enough to read through the retro pixel look
  sprite.position.y = 2.6; // above the cap
  sprite.visible = false;
  sprite.raycast = () => {}; // never in the way of aiming at a cable
  head.add(sprite);
  let left = 0;
  let age = 0;           // seconds since the line started
  let popping = false;   // does this line pop in?
  let fresh = false;     // waiting for the first update to measure distance
  let range = SPEECH.talkRange; // how far this line carries

  return {
    // line: { ru, pl, state } from data/guards.js
    say(line) {
      draw(canvas, line, SHOUTS.has(line.state));
      tex.needsUpdate = true;
      range = speechRange(line.state);
      left = SHOW_FOR;
      age = 0; fresh = true; popping = false;
      sprite.visible = true;
    },
    update(dt, camera) {
      if (left <= 0) return;
      left -= dt;
      age += dt;
      const dist = camera ? sprite.getWorldPosition(_p).distanceTo(camera.position) : 0;
      if (fresh) { fresh = false; popping = dist <= POP_DISTANCE; }
      // 0 up close .. 1 at the end of the speech range
      const from = Math.min(FADE_FROM, range * 0.4);
      const k = Math.min(1, Math.max(0, (dist - from) / (range - from)));
      const byDistance = 1 - k * (1 - FAR_OPACITY);
      // Fades out smoothly just before the limit; beyond it the line is simply not heard.
      const edge = camera ? Math.min(1, Math.max(0, (range - dist) / (range * (1 - SPEECH.fadeShare)))) : 1;
      sprite.material.opacity = byDistance * edge * Math.min(1, left / FADE);
      // Grow gently with distance to stay readable; pop-in multiplies on top.
      let m = 1 + k * (FAR_SCALE - 1);
      if (popping && age < POP_TIME) m *= POP_START + (1 - POP_START) * easeOutBack(age / POP_TIME);
      sprite.scale.set(3.2 * m, 0.8 * m, 1);
      if (left <= 0) sprite.visible = false;
    },
    hide() { left = 0; sprite.visible = false; },
  };
}

const _p = new THREE.Vector3();

// Ends at 1 after a small overshoot.
function easeOutBack(t) {
  const c1 = POP_OVERSHOOT, c3 = c1 + 1;
  return 1 + c3 * (t - 1) ** 3 + c1 * (t - 1) ** 2;
}

function draw(canvas, { ru = '', pl = '' }, shout) {
  const g = canvas.getContext('2d');
  const W = canvas.width, H = canvas.height;
  g.clearRect(0, 0, W, H);
  g.font = 'bold 30px monospace';
  const ruText = fit(g, ru, W - 40);
  g.font = '22px monospace';
  const plText = fit(g, pl, W - 40);
  // Dark panel bubble with a plank-brown edge and a little tail pointing down at him.
  g.fillStyle = 'rgba(38,34,27,.88)';
  g.strokeStyle = shout ? '#ff8a3c' : '#5a4632';
  g.lineWidth = 3;
  g.beginPath();
  g.roundRect(6, 6, W - 12, H - 30, 12);
  g.moveTo(W / 2 - 14, H - 24); g.lineTo(W / 2, H - 6); g.lineTo(W / 2 + 14, H - 24);
  g.fill();
  g.stroke();
  g.textAlign = 'center';
  g.font = 'bold 30px monospace';
  g.fillStyle = shout ? '#ff8a3c' : '#e8dfc8';
  g.fillText(ruText, W / 2, 46);
  g.font = '22px monospace';
  g.fillStyle = '#8e8a7c';
  g.fillText(plText, W / 2, 80);
}

// Shorten a line with "…" until it fits the bubble.
function fit(g, text, width) {
  if (g.measureText(text).width <= width) return text;
  let t = text;
  while (t.length > 1 && g.measureText(t + '…').width > width) t = t.slice(0, -1);
  return t + '…';
}

// The awareness mark above his head: a "?" that fills from paper to orange as he
// becomes sure someone's there, and a "!" once he's after you.
export function createAwarenessMark(head) {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 64;
  const tex = new THREE.CanvasTexture(canvas);
  const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map: tex, transparent: true, depthWrite: false }));
  sprite.scale.set(0.45, 0.45, 1);
  sprite.position.y = 2.2;
  sprite.visible = false;
  sprite.raycast = () => {};
  head.add(sprite);
  let shown = '';
  return {
    // awareness 0..1; hunting = he's coming for you
    update(awareness, hunting, markFrom) {
      const key = hunting ? '!' : awareness >= markFrom ? `?${Math.round(awareness * 10)}` : '';
      sprite.visible = key !== '';
      if (key === shown) return;
      shown = key;
      if (!key) return;
      const g = canvas.getContext('2d');
      g.clearRect(0, 0, 64, 64);
      // The mark fills from the bottom up with orange as he grows surer.
      const fill = hunting ? 1 : awareness;
      g.font = 'bold 52px monospace';
      g.textAlign = 'center';
      g.lineWidth = 6;
      g.strokeStyle = 'rgba(20,18,14,.9)';
      g.strokeText(hunting ? '!' : '?', 32, 52);
      g.fillStyle = '#e8dfc8';
      g.fillText(hunting ? '!' : '?', 32, 52);
      g.save();
      g.beginPath();
      g.rect(0, 64 - 58 * fill, 64, 64);
      g.clip();
      g.fillStyle = '#ff8a3c';
      g.fillText(hunting ? '!' : '?', 32, 52);
      g.restore();
      tex.needsUpdate = true;
    },
    hide() { sprite.visible = false; shown = ''; },
  };
}
