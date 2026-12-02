// Using the barrel stove: look at it and press E to burn all your cables.
// A "Palenie kabli…" bar fills while the fire roars, then a message says
// what you got, e.g. "Spalono 2 kable → 0.8 kg Miedź opalona".
import { createInteraction } from '../interact.js';
import { METALS } from '../data/metals.js';
import { STOVE } from '../data/cellar.js';
import { hasCablesToBurn, burnAllCables } from './burning.js';

// stove: from createBarrelStove. isPlaying: false while the pause screen is up.
export function createStoveStation(camera, stove, isPlaying) {
  const ui = createBurnUI();
  let timer = null; // seconds left while burning, null when idle

  const use = createInteraction(camera, stove.object, {
    text: 'Spal kable w piecu',
    maxDistance: 2.4,
    onUse() {
      if (timer !== null) return; // already burning
      if (!hasCablesToBurn()) {
        ui.message('Nie masz kabli do spalenia. Przywieź je z wyprawy.', '#e8c98a');
        return;
      }
      timer = STOVE.burnSeconds;
      stove.setBurning(true);
    },
  });

  function finish() {
    const result = burnAllCables();
    const metals = Object.entries(result.metals)
      .map(([id, kg]) => `${Math.round(kg * 10) / 10} kg ${METALS[id].name}`)
      .join(', ');
    ui.message(`Spalono ${result.pieces} ${piecesWord(result.pieces)} → ${metals}`, '#ffb36b');
  }

  return {
    update(dt) {
      if (isPlaying()) use.update();
      else use.reset();
      if (timer === null) return;
      timer -= dt;
      ui.progress(1 - timer / STOVE.burnSeconds);
      if (timer <= 0) {
        timer = null;
        stove.setBurning(false);
        ui.hideProgress();
        finish();
      }
    },
    // Leaving the cellar mid-burn: finish the job at once, so nothing is lost.
    reset() {
      use.reset();
      if (timer !== null) {
        timer = null;
        stove.setBurning(false);
        ui.hideProgress();
        finish();
      }
    },
  };
}

// Polish needs the right word form: 1 kabel, 2–4 kable, 5+ kabli.
function piecesWord(n) {
  if (n === 1) return 'kabel';
  const last = n % 10, lastTwo = n % 100;
  return last >= 2 && last <= 4 && (lastTwo < 12 || lastTwo > 14) ? 'kable' : 'kabli';
}

function createBurnUI() {
  const box = document.createElement('div');
  box.style.cssText = 'position:fixed;left:50%;bottom:60px;transform:translateX(-50%);display:none;' +
    'color:#ffc27a;font:bold 16px monospace;text-align:center;text-shadow:0 0 6px #000;pointer-events:none;';
  box.innerHTML = '<div>🔥 Palenie kabli…</div><div style="width:240px;height:6px;margin-top:6px;background:rgba(0,0,0,.5);border:1px solid #a5653a">' +
    '<div style="height:100%;width:0;background:#ff8a3a"></div></div>';
  document.body.appendChild(box);
  const bar = box.lastChild.firstChild;

  const note = document.createElement('div');
  note.style.cssText = 'position:fixed;left:0;right:0;top:18%;text-align:center;display:none;' +
    'font:15px monospace;text-shadow:0 0 6px #000;pointer-events:none;';
  document.body.appendChild(note);
  let noteTimer = null;

  return {
    progress(share) {
      box.style.display = 'block';
      bar.style.width = `${Math.min(100, share * 100)}%`;
    },
    hideProgress() { box.style.display = 'none'; },
    message(text, color) {
      note.textContent = text;
      note.style.color = color;
      note.style.display = 'block';
      clearTimeout(noteTimer);
      noteTimer = setTimeout(() => (note.style.display = 'none'), 3500);
    },
  };
}
