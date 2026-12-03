// Using the stripping bench: look at it and press E. Your cables are stripped
// one by one (copper-richest first). Slower than burning, but the copper
// comes out bright (best price) and there's no smoke. Press E again to stop.
import { createInteraction } from '../interact.js';
import { ITEMS } from '../data/items.js';
import { addMetal, removeMetal } from '../state.js';
import { effectsOf } from './upgrades.js';
import { burnFuel, noPowerNote } from './power.js';
import { hasCables, nextCableToStrip, addUp } from './processing.js';
import { openStrippingMinigame, cancelStrippingMinigame, stripWithResult } from '../minigames/stripping.js';
import { createWorkUI, piecesWord, metalsText } from './workUI.js';

// onStart: optional, called when a strip job begins (the knife sound).
export function createStripStation(camera, bench, isPlaying, onStart = () => {}) {
  const ui = createWorkUI({ text: '#ffe0b0', border: '#9a7a4a', fill: '#e8a060' });
  let job = null; // { item, piecesDone, got, playing }

  function startNext() {
    const item = nextCableToStrip();
    if (!item) return false;
    job.item = item;
    return true;
  }

  function finishJob() {
    if (job.piecesDone > 0) {
      ui.message(`Odizolowano ${job.piecesDone} ${piecesWord(job.piecesDone)} → ${metalsText(job.got)}`, '#ffd28a');
    }
    ui.hideProgress();
    job = null;
  }

  const use = createInteraction(camera, bench.object, {
    text: 'Zdejmij izolację (wolno, ale miedź błyszcząca)',
    maxDistance: 2.4,
    onUse() {
      if (job) { finishJob(); return; } // E again: stop after what's done so far
      if (!hasCables()) {
        ui.message('Nie masz kabli do odizolowania. Przywieź je z wyprawy.', '#e8c98a');
        return;
      }
      job = { piecesDone: 0, got: {} };
      const note = noPowerNote('strippingBench'); // level 3 without generator fuel
      if (note) ui.message(note, '#e8c98a');
      onStart();
      startNext();
    },
  });

  return {
    update(dt) {
      if (isPlaying()) use.update();
      else use.reset();
      if (!job || job.playing) return;
      // The stripping minigame decides the grade (and yield) of each cable. Esc = nothing consumed.
      const mine = job;
      mine.playing = true;
      ui.progress(`✂️ ${ITEMS[job.item].name}`, 0);
      openStrippingMinigame({ itemId: job.item }).then((result) => {
        if (job !== mine) return; // stopped meanwhile (left the cellar)
        if (result) {
          const got = stripWithResult(job.item, result);
          // A better tool wastes less copper (extra bright copper); the motor loses a little.
          const bonus = (got.copper_bright ?? 0) * (effectsOf('strippingBench').copperYield - 1);
          if (bonus > 0) { addMetal('copper_bright', bonus); got.copper_bright += bonus; }
          else if (bonus < 0 && removeMetal('copper_bright', -bonus)) got.copper_bright += bonus;
          burnFuel('strippingBench'); // the motor ran: burns generator fuel
          addUp(job.got, got);
          job.piecesDone += 1;
        }
        finishJob();
      });
    },
    // Leaving the cellar: stop. Finished cables are done, the rest stay as cables.
    reset() {
      use.reset();
      cancelStrippingMinigame();
      if (job) finishJob();
    },
  };
}
