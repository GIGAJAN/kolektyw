// Using the barrel stove: look at it and press E to burn all your cables.
// A "Palenie kabli…" bar fills while the fire roars, then a message says
// what you got, e.g. "Spalono 2 kable → 0.8 kg Miedź opalona".
import { createInteraction } from '../interact.js';
import { effectsOf } from './upgrades.js';
import { hasCables, burnAllCables } from './processing.js';
import { createWorkUI, piecesWord, metalsText } from './workUI.js';
import { addSmoke } from './heat.js';

// stove: from createBarrelStove. isPlaying: false while the pause screen is up.
export function createStoveStation(camera, stove, isPlaying) {
  const ui = createWorkUI({ text: '#ffc27a', border: '#a5653a', fill: '#ff8a3a' });
  let timer = null; // seconds left while burning, null when idle
  let total = 1;    // how long this burn takes (depends on the stove level)

  const use = createInteraction(camera, stove.object, {
    text: 'Spal kable w piecu',
    maxDistance: 2.4,
    onUse() {
      if (timer !== null) return; // already burning
      if (!hasCables()) {
        ui.message('Nie masz kabli do spalenia. Przywieź je z wyprawy.', '#e8c98a');
        return;
      }
      total = timer = effectsOf('stove').burnSeconds;
      stove.setBurning(true);
    },
  });

  function finish() {
    const result = burnAllCables();
    const heat = addSmoke(result.plasticKg);
    ui.message(`Spalono ${result.pieces} ${piecesWord(result.pieces)} → ${metalsText(result.metals)} · dym: +${heat} Heat`, '#ffb36b');
  }

  return {
    update(dt) {
      if (isPlaying()) use.update();
      else use.reset();
      if (timer === null) return;
      timer -= dt;
      ui.progress('🔥 Palenie kabli…', 1 - timer / total);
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
