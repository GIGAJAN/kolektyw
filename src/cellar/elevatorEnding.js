// The ending (#88): E at the capsule asks "Odlatujesz?", then a short scripted ride up the tether:
// the capsule climbs, the courtyard and the block drop away into the fog (the guard waves his
// bottle from the bottom), the town's lights appear, the screen fades into a dark sky with stars,
// and the credits roll. Then "Grać dalej" (back to the cellar, the elevator stays finished) or
// "Nowa gra" (?newgame). The camera is driven here every frame, after the player's controls.
import * as THREE from 'three';
import { SITE, ENDING, CREDITS } from '../data/courtyard.js';
import { createInteraction } from '../interact.js';
import { isFinished } from '../elevator.js';
import { autosave } from '../ui/savedFlash.js';
import { setMusicMood } from '../audio/music.js';
import { openPanel, closePanel } from '../ui/uiLock.js';

const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };

// scene/guard/sky/site come from the courtyard; sfx from courtyardAudio.js; goTo = views.goTo.
export function createEnding(camera, { scene, site, guard, sky, sfx, isPlaying, goTo }) {
  let confirming = false, running = false, t = 0, creditsShown = false;
  const fog0 = { near: scene.fog.near, far: scene.fog.far };

  // ---- the "Odlatujesz?" question (answered with keys, so the mouse stays grabbed) ----
  const ask = document.createElement('div');
  ask.style.cssText = 'position:fixed;inset:0;z-index:25;display:none;align-items:center;justify-content:center;' +
    'background:rgba(8,7,5,.6);font:14px monospace;color:#e8dfc8;';
  ask.innerHTML = `
    <div style="width:min(440px,92vw);background:#26221b;border:2px solid #6b604c;border-radius:6px;padding:20px 22px;text-align:center;box-shadow:0 0 30px #000">
      <div style="font:bold 22px monospace;letter-spacing:2px;color:#e0b25a">Odlatujesz?</div>
      <div style="opacity:.8;margin:10px 0 16px">Lina trzyma. Kapsuła mruga na zielono.<br>Strażnik czeka na dole z butelką.</div>
      <div style="display:flex;gap:10px;justify-content:center">
        <button data-yes style="${btn('#e0b25a')}">T: tak, odlatuję</button>
        <button data-no style="${btn('#8a8170')}">N: jeszcze nie</button>
      </div>
    </div>`;
  document.body.appendChild(ask);
  const closeAsk = () => { confirming = false; ask.style.display = 'none'; };
  const openAsk = () => { if (!isFinished() || confirming || running) return; confirming = true; ask.style.display = 'flex'; };
  ask.querySelector('[data-no]').addEventListener('click', closeAsk);
  ask.querySelector('[data-yes]').addEventListener('click', () => start());
  const keys = (e) => {
    if (!confirming) return;
    if (e.type === 'keydown') {
      if (e.code === 'KeyT' || e.code === 'KeyY') start();
      else if (e.code === 'KeyN' || e.code === 'Escape') closeAsk();
    }
    e.stopImmediatePropagation(); // no walking or E presses behind the question
  };
  window.addEventListener('keydown', keys, true);
  window.addEventListener('keyup', keys, true);

  // ---- night sky + credits layer (invisible until the ride is nearly over) ----
  const veil = document.createElement('div');
  veil.style.cssText = 'position:fixed;inset:0;z-index:30;display:none;opacity:0;overflow:hidden;pointer-events:none;' +
    `background:#05060c url(${starsImage()});color:#e8dfc8;font:16px/1.5 monospace;text-align:center;`;
  document.body.appendChild(veil);
  const roll = document.createElement('div');
  roll.style.cssText = 'position:absolute;left:0;right:0;top:0;padding:0 6vw;transform:translateY(100vh);text-shadow:0 0 8px #000;';
  veil.appendChild(roll);
  buildCredits(roll, () => goTo('cellar'));

  function start(from = 0) { // from: seconds into the ride to begin at (debug only)
    closeAsk();
    if (running || !isFinished()) return;
    autosave();
    running = true; t = from; creditsShown = false;
    guard.setWave(1);
    sfx.launch();
    setMusicMood('ending'); // the rising theme, then the resolution under the credits
    veil.style.display = 'block';
    veil.style.opacity = '0';
    roll.style.transform = 'translateY(100vh)';
  }

  // ---- the ride: camera path from the capsule to the tower cap, then straight up the tether ----
  const origin = new THREE.Vector3(SITE.x, 0, SITE.z);
  const start0 = site.capsulePos.clone().add(origin).setY(2.0);
  const cap = site.towerTop.clone().setY(site.towerTop.y + 1.5);
  const top = new THREE.Vector3(SITE.x, ENDING.riseHeight, SITE.z);
  const L1 = start0.distanceTo(cap), L2 = cap.distanceTo(top);
  const pos = new THREE.Vector3(), d0 = new THREE.Vector3(), d1 = new THREE.Vector3(0.3, -0.35, -1).normalize(), d2 = new THREE.Vector3(0.2, 1, -0.3).normalize();
  const dir = new THREE.Vector3(), guardAt = new THREE.Vector3();

  function ride(dt) {
    t += dt;
    const s = Math.min(1, t / ENDING.rideSeconds);
    const dist = (s * s * (3 - 2 * s)) * (L1 + L2); // slow start, slow arrival
    if (dist < L1) pos.lerpVectors(start0, cap, dist / L1);
    else pos.lerpVectors(cap, top, (dist - L1) / L2);
    pos.x += (Math.random() - 0.5) * 0.02 * (1 + s * 2); pos.z += (Math.random() - 0.5) * 0.02 * (1 + s * 2);
    camera.position.copy(pos);
    // The capsule rides along (its group sits at capsulePos + origin).
    site.capsule.position.copy(pos).sub(site.capsulePos).sub(origin).setY(pos.y - 2.0);

    guard.object.getWorldPosition(guardAt).y += 1.2;
    d0.subVectors(guardAt, pos).normalize();
    dir.lerpVectors(d0, d1, smooth(0.2, 0.5, s));
    dir.lerp(d2, smooth(0.62, 0.95, s)).normalize();
    camera.lookAt(pos.x + dir.x, pos.y + dir.y, pos.z + dir.z);

    // The yard drops into the fog; the town's lights and the stars come out.
    scene.fog.near = THREE.MathUtils.lerp(fog0.near, 90, smooth(0.15, 0.6, s));
    scene.fog.far = THREE.MathUtils.lerp(fog0.far, 700, smooth(0.15, 0.6, s));
    sky.townMat.opacity = smooth(10, 70, pos.y) * (1 - smooth(0.85, 1, s));
    sky.starMat.opacity = 0.35 + 0.65 * smooth(0.3, 0.9, s);

    // The slow fade into the dark sky, then the credits.
    const fadeS = ENDING.fadeStart / ENDING.rideSeconds;
    veil.style.opacity = String(smooth(fadeS, 1, s));
    if (s >= 1 && !creditsShown) showCredits();
  }

  function showCredits() {
    creditsShown = true;
    openPanel('credits'); // the credits have buttons: the mouse is theirs
    veil.style.pointerEvents = 'auto';
    const end = -(roll.offsetHeight - innerHeight * 0.6);
    roll.animate([{ transform: `translateY(${innerHeight}px)` }, { transform: `translateY(${end}px)` }],
      { duration: ENDING.creditsSeconds * 1000, easing: 'linear', fill: 'forwards' });
    roll.style.transform = `translateY(${end}px)`; // so the buttons stay put after the animation
  }

  const use = createInteraction(camera, site.capsuleHit, { text: 'Kapsuła: odlecieć?', maxDistance: 4.5, onUse: openAsk });

  return {
    start,
    get running() { return running || confirming; },
    update(dt) {
      if (running) { ride(dt); return; }
      if (isPlaying() && isFinished() && !confirming) use.update();
      else use.reset();
    },
    // Leaving the courtyard (also "Grać dalej"): put everything back as it was.
    reset() {
      use.reset();
      closeAsk();
      running = false; creditsShown = false;
      closePanel('credits');
      sfx.stopLaunch();
      guard.setWave(0);
      veil.style.display = 'none';
      veil.style.pointerEvents = 'none';
      for (const a of roll.getAnimations()) a.cancel();
      site.capsule.position.set(0, 0, 0);
      scene.fog.near = fog0.near; scene.fog.far = fog0.far;
      sky.townMat.opacity = 0; sky.starMat.opacity = 0.35;
    },
  };
}

const btn = (bg) => `padding:8px 14px;cursor:pointer;color:#1d1a14;background:${bg};border:1px solid #8a6a2a;border-radius:3px;font:bold 14px monospace;`;

// The credits text from data/courtyard.js, ending with the two buttons.
function buildCredits(root, onContinue) {
  const add = (css, text) => { const d = document.createElement('div'); d.style.cssText = css; d.textContent = text; root.appendChild(d); };
  for (const row of CREDITS) {
    if (row.big) add('font:bold 48px monospace;letter-spacing:8px;color:#e0b25a;margin:10px 0', row.big);
    else if (row.head) add('font:bold 15px monospace;letter-spacing:3px;color:#e0b25a;text-transform:uppercase;margin:6px 0', row.head);
    else if (row.line) add('font-size:18px', row.line);
    else if (row.small) add('font-size:12px;opacity:.7;margin:3px 0', row.small);
    else add('height:36px', '');
  }
  const row = document.createElement('div');
  row.style.cssText = 'display:flex;gap:14px;justify-content:center;margin:10px 0 40px';
  const go = document.createElement('button');
  go.textContent = 'Grać dalej';
  go.style.cssText = btn('#e0b25a');
  go.addEventListener('click', onContinue);
  const again = document.createElement('button');
  again.textContent = 'Nowa gra';
  again.style.cssText = btn('#8a8170');
  again.addEventListener('click', () => { location.href = location.pathname + '?newgame'; });
  row.append(go, again);
  root.appendChild(row);
}

// A tiny star field painted once on a canvas, used as the night sky behind the credits.
function starsImage() {
  const c = document.createElement('canvas');
  c.width = c.height = 512;
  const g = c.getContext('2d');
  g.fillStyle = '#05060c';
  g.fillRect(0, 0, 512, 512);
  let seed = 3;
  const rand = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  for (let i = 0; i < 140; i++) {
    g.fillStyle = `rgba(215,221,232,${0.3 + rand() * 0.7})`;
    const r = rand() < 0.1 ? 1.6 : 0.9;
    g.fillRect(rand() * 512, rand() * 512, r, r);
  }
  return c.toDataURL();
}
