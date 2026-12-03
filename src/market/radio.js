// The cellar radio: a small Soviet-style receiver on a table by the back wall.
// Look at it and press E: it tunes in (static sweep, a warbly station jingle,
// a murmuring announcer nobody can understand) while a small panel types out
// today's news in Polish. The news itself comes from events.js.
// Usage in the cellar scene: const radio = createRadio(scene, camera, isPlaying);
// then radio.update(dt) every frame and radio.reset() when leaving the cellar.
import * as THREE from 'three';
import { createInteraction } from '../interact.js';
import { attachSound, playBuffer, makeBuffer, noise, env } from '../audio/audio.js';
import { RADIO } from '../data/news.js';
import { todaysBulletin } from './events.js';
import { policeBulletin } from '../cellar/police.js'; // "milicja kręci się po osiedlu" when Heat is high
import { CONTROLS } from '../data/controls.js';
import { state } from '../state.js';
import { forecastText } from '../world/weather.js';
import { moonPhase, moonName } from '../world/calendar.js';
import { openPanel, closePanel } from '../ui/uiLock.js';

const TAU = Math.PI * 2;

// ---- The object ----

function buildRadioModel() {
  const g = new THREE.Group();
  g.position.set(0.9, 0, -4.55); // on the floor of the cellar, against the back wall
  const mat = (color, extra = {}) => new THREE.MeshStandardMaterial({ color, roughness: 0.85, ...extra });
  const wood = mat(0x5a4632, { roughness: 0.9 });
  const body = mat(0x4a4f3f);           // guard-coat green-grey
  const dark = mat(0x2b2d27);
  const dialMat = mat(0xe8dfc8, { emissive: 0xffe3a8, emissiveIntensity: 0 });
  const needleMat = mat(0x8a4a35);
  const add = (geo, m, x, y, z, parent = g) => {
    const mesh = new THREE.Mesh(geo, m);
    mesh.position.set(x, y, z);
    mesh.castShadow = mesh.receiveShadow = true;
    parent.add(mesh);
    return mesh;
  };
  const box = (sx, sy, sz) => new THREE.BoxGeometry(sx, sy, sz);

  // Small wooden table.
  add(box(0.8, 0.04, 0.45), wood, 0, 0.76, 0);
  for (const [x, z] of [[-0.36, -0.19], [0.36, -0.19], [-0.36, 0.19], [0.36, 0.19]]) add(box(0.04, 0.74, 0.04), wood, x, 0.37, z);

  // The receiver, facing into the room (+z).
  const r = new THREE.Group();
  r.position.set(0, 0.78, 0);
  g.add(r);
  add(box(0.4, 0.22, 0.16), body, 0, 0.11, 0, r);
  add(box(0.42, 0.02, 0.18), dark, 0, 0.23, 0, r);                 // lid
  add(box(0.17, 0.15, 0.01), dark, -0.1, 0.11, 0.082, r);          // speaker cloth
  for (let i = 0; i < 5; i++) add(box(0.15, 0.008, 0.012), body, -0.1, 0.055 + i * 0.027, 0.09, r); // grille slats
  add(box(0.15, 0.05, 0.01), dialMat, 0.1, 0.16, 0.082, r);        // dial window
  const needle = add(box(0.004, 0.05, 0.014), needleMat, 0.1, 0.16, 0.09, r);
  for (const x of [0.055, 0.145]) {
    const knob = add(new THREE.CylinderGeometry(0.025, 0.025, 0.03, 12), dark, x, 0.07, 0.095, r);
    knob.rotation.x = Math.PI / 2;
  }
  const aerial = add(new THREE.CylinderGeometry(0.004, 0.004, 0.45, 5), dark, 0.17, 0.45, -0.04, r);
  aerial.rotation.z = -0.25;
  return { group: g, needle, dialMat };
}

// ---- Synthesised sounds (built on first use, once the audio is running) ----

// The tuning sweep: filtered static with a whistle that glides up and down.
function sweepBuffer(len) {
  let lp = 0, ph = 0;
  return makeBuffer(len, (t) => {
    const u = t / len;
    lp += (0.08 + 0.5 * Math.sin(Math.PI * u) ** 2) * (noise() - lp);
    const f = 250 + 2200 * Math.abs(Math.sin(u * Math.PI * 1.5));
    ph += (TAU * f) / 22050;
    const edge = Math.min(1, t / 0.05) * Math.min(1, (len - t) / 0.2);
    return (lp * 1.4 + Math.sin(ph) * 0.14 * (1 - u * 0.7)) * edge;
  });
}

// The station chime: four notes, a little out of tune and warbling like shortwave.
function jingleBuffer(len) {
  const notes = [523.25, 659.25, 783.99, 1046.5].map((f) => f * 1.012);
  const each = len / notes.length;
  let ph = 0, lp = 0;
  return makeBuffer(len, (t) => {
    const k = Math.min(notes.length - 1, Math.floor(t / each));
    const tn = t - k * each;
    ph += (TAU * notes[k] * (1 + 0.012 * Math.sin(TAU * 5.5 * t))) / 22050; // vibrato = the warble
    const tone = Math.sin(ph) + 0.3 * Math.sin(2 * ph) + 0.12 * Math.sin(3 * ph);
    const fade = 0.75 + 0.25 * Math.sin(TAU * 0.9 * t);                      // the signal drifts
    lp += 0.25 * (noise() - lp);
    return (tone * env(tn, 0.012, 0.22) * 0.38 + lp * 0.12) * fade * Math.min(1, (len - t) / 0.1);
  });
}

// The announcer: a buzzing voice pushed through two moving "mouth" resonances,
// chopped into syllables. It sounds like speech from the next room, and says nothing.
function voiceBuffer(len) {
  const sr = 22050;
  const syl = [];
  for (let t = 0.05; t < len - 0.3;) {
    const dur = 0.13 + Math.random() * 0.17;
    syl.push({ t0: t, t1: t + dur, f0: 95 + Math.random() * 40, f1: 350 + Math.random() * 450, f2: 900 + Math.random() * 1300, amp: 0.5 + Math.random() * 0.5 });
    t += dur + (Math.random() < 0.18 ? 0.25 + Math.random() * 0.2 : 0.02); // now and then a breath
  }
  let k = 0, phase = 0, a1 = 0, a2 = 0, b1 = 0, b2 = 0, setup = -1;
  const co = [0, 0, 0, 0];
  return makeBuffer(len, (t) => {
    while (k < syl.length - 1 && t > syl[k].t1 && t > syl[k + 1].t0) k++;
    const s = syl[k];
    if (setup !== k) { // new syllable: retune the two resonators
      setup = k;
      const r1 = Math.exp(-Math.PI * 90 / sr), r2 = Math.exp(-Math.PI * 140 / sr);
      co[0] = 2 * r1 * Math.cos(TAU * s.f1 / sr); co[1] = -r1 * r1;
      co[2] = 2 * r2 * Math.cos(TAU * s.f2 / sr); co[3] = -r2 * r2;
    }
    const inside = t >= s.t0 && t <= s.t1;
    const amp = inside ? Math.sin(Math.PI * (t - s.t0) / (s.t1 - s.t0)) ** 2 * s.amp : 0;
    phase = (phase + s.f0 / sr) % 1;
    const x = (phase * 2 - 1) * 0.7 + noise() * 0.3 * 1.2; // buzz plus breath
    const y1 = 0.012 * x + co[0] * a1 + co[1] * a2; a2 = a1; a1 = y1;
    const y2 = 0.02 * x + co[2] * b1 + co[3] * b2; b2 = b1; b1 = y2;
    return (y1 * 5 + y2 * 3) * amp;
  });
}

// Low static with the odd crackle, to sit under everything.
function bedBuffer(len) {
  let lp = 0, pop = 0;
  return makeBuffer(len, () => {
    lp += 0.3 * (noise() - lp);
    if (Math.random() < 0.0006) pop = 0.8 * (Math.random() < 0.5 ? 1 : -1);
    pop *= 0.9;
    return lp * 0.45 + pop;
  });
}

// ---- The panel ----

function createPanel(onClose) {
  const root = document.createElement('div');
  root.style.cssText = 'position:fixed;inset:0;z-index:20;display:none;align-items:flex-end;justify-content:center;' +
    'background:rgba(8,7,5,.45);font:14px monospace;color:#e8dfc8;padding-bottom:6vh;';
  root.innerHTML = `
    <div style="width:min(520px,94vw);max-height:80vh;overflow:auto;background:#26221b;border:2px solid #6b604c;border-radius:6px;padding:16px 18px;box-shadow:0 0 30px #000">
      <div style="font:bold 18px monospace;letter-spacing:2px;color:#e0b25a">📻 RADIO</div>
      <div data-status style="opacity:.7;margin:2px 0 10px"></div>
      <div data-lines></div>
      <div style="display:flex;justify-content:flex-end;margin-top:12px">
        <button data-close style="padding:6px 12px;cursor:pointer;color:#1d1a14;background:#8a8170;border:1px solid #6b604c;border-radius:3px;font:bold 13px monospace">Wyłącz radio (Esc)</button>
      </div>
    </div>`;
  document.body.appendChild(root);
  root.querySelector('[data-close]').addEventListener('click', onClose);
  return {
    root,
    status: root.querySelector('[data-status]'),
    lines: root.querySelector('[data-lines]'),
  };
}

// ---- Putting it together ----

export function createRadio(scene, camera, isPlaying) {
  const model = buildRadioModel();
  scene.add(model.group);

  let phase = 'off'; // off -> sweep -> jingle -> talk -> done
  let clock = 0;
  let sounds = null;   // { bed, fx, voice }, made on first tune-in
  let buffers = null;
  let typing = null;   // { fields: [{ el, text }], shown } while the text types

  const panel = createPanel(close);
  const sweepEnd = RADIO.sweepSeconds, jingleEnd = RADIO.sweepSeconds + RADIO.jingleSeconds;

  function stopSounds() {
    if (!sounds) return;
    for (const s of Object.values(sounds)) if (s?.isPlaying) s.stop();
  }

  function open() {
    if (phase !== 'off') return;
    phase = 'sweep';
    clock = 0;
    typing = null;
    openPanel('radio'); // the panel takes the mouse
    panel.lines.innerHTML = '';
    panel.status.textContent = 'Szukam stacji…';
    panel.root.style.display = 'flex';
    model.dialMat.emissiveIntensity = 0.9;
    if (!sounds) {
      const make = () => attachSound(model.group, scene, { refDistance: RADIO.refDistance });
      sounds = { bed: make(), fx: make(), voice: make() };
      buffers = {
        sweep: sweepBuffer(RADIO.sweepSeconds), jingle: jingleBuffer(RADIO.jingleSeconds),
        voice: voiceBuffer(4), bed: bedBuffer(2),
      };
    }
    playBuffer(sounds.bed, buffers.bed, { loop: true, volume: RADIO.staticBed });
    playBuffer(sounds.fx, buffers.sweep, { volume: RADIO.sweepVolume });
  }

  function close() {
    phase = 'off';
    typing = null;
    stopSounds();
    panel.root.style.display = 'none';
    model.dialMat.emissiveIntensity = 0;
    closePanel('radio');
  }

  // Lay out today's bulletin as empty lines that the typewriter fills in.
  function startTyping() {
    panel.status.textContent = 'Wiadomości z rynku';
    const fields = [];
    // The weather for tomorrow (it is wrong now and then) and the moon, after the news (#206).
    const weather = { headline: forecastText(state.day), meaning: `Księżyc: ${moonName(moonPhase(state.day, state.minutes))}.`, note: 'Prognoza nie zawsze się sprawdza.' };
    for (const item of [...policeBulletin(), ...todaysBulletin(), weather]) {
      const block = document.createElement('div');
      block.style.cssText = 'padding:8px 0;border-bottom:1px dashed #5a5040;';
      const parts = [
        ['headline', item.headline, 'font-weight:bold;color:#e8dfc8'],
        ['meaning', item.meaning, 'color:#e0b25a;margin-top:3px'],
        ['detail', item.detail, 'opacity:.8;font-size:12px;margin-top:3px'],
        ['note', item.note, 'opacity:.6;font-size:12px;font-style:italic;margin-top:3px'],
      ];
      for (const [, text, css] of parts) {
        if (!text) continue;
        const el = document.createElement('div');
        el.style.cssText = css;
        block.appendChild(el);
        fields.push({ el, text });
      }
      panel.lines.appendChild(block);
    }
    typing = { fields, shown: 0, total: fields.reduce((n, f) => n + f.text.length, 0) };
  }

  function typeStep(dt) {
    typing.shown = Math.min(typing.total, typing.shown + RADIO.typeSpeed * dt);
    let left = Math.floor(typing.shown);
    for (const f of typing.fields) {
      const n = Math.max(0, Math.min(f.text.length, left));
      f.el.textContent = f.text.slice(0, n);
      left -= f.text.length;
    }
    return typing.shown >= typing.total;
  }

  // While the panel is open keys don't reach the game (no walking behind it); Esc or E turns it off.
  const swallowKeys = (e) => {
    if (phase === 'off') return;
    if ((e.code === 'Escape' || e.code === CONTROLS.use.code) && e.type === 'keydown') close();
    e.stopImmediatePropagation();
  };
  window.addEventListener('keydown', swallowKeys, true);
  window.addEventListener('keyup', swallowKeys, true);

  const use = createInteraction(camera, model.group, { text: 'Włącz radio', maxDistance: RADIO.interactDistance, onUse: open });

  return {
    update(dt) {
      if (isPlaying() && phase === 'off') use.update();
      else use.reset();
      if (phase === 'off') return;
      clock += dt;
      // The needle sweeps along the dial while tuning, then rests on the station.
      const u = Math.min(1, clock / sweepEnd);
      model.needle.position.x = 0.1 + Math.sin(u * Math.PI * 3) * 0.06 * (1 - u * 0.8);
      if (phase === 'sweep' && clock >= sweepEnd) {
        phase = 'jingle';
        playBuffer(sounds.fx, buffers.jingle, { volume: RADIO.jingleVolume });
      } else if (phase === 'jingle' && clock >= jingleEnd) {
        phase = 'talk';
        playBuffer(sounds.voice, buffers.voice, { loop: true, volume: RADIO.voiceMurmur });
        startTyping();
      } else if (phase === 'talk' && typeStep(dt)) {
        phase = 'done';
        if (sounds.voice.isPlaying) sounds.voice.stop(); // the announcer stops with the last word
      }
    },
    reset() { use.reset(); close(); },
  };
}
