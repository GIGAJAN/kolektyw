// Using the stripping bench: look at it and press E. Your cables are stripped
// one by one (copper-richest first). Slower than burning, but the copper
// comes out bright (best price) and there's no smoke. Press E again to stop.
import { createInteraction } from '../interact.js';
import { ITEMS } from '../data/items.js';
import { BENCH } from '../data/cellar.js';
import { hasCables, nextCableToStrip, countCables, processCable, addUp } from './processing.js';
import { openStrippingMinigame, cancelStrippingMinigame, stripWithResult } from '../minigames/stripping.js';
import { createWorkUI, piecesWord, metalsText } from './workUI.js';

const secondsFor = (itemId) => BENCH.secondsPerCable + BENCH.secondsPerKg * ITEMS[itemId].weightKg;

export function createStripStation(camera, bench, isPlaying) {
  const ui = createWorkUI({ text: '#ffe0b0', border: '#9a7a4a', fill: '#e8a060' });
  let job = null; // { item, timer, total, done, piecesDone, got }

  function startNext() {
    const item = nextCableToStrip();
    if (!item) return false;
    job.item = item;
    job.timer = secondsFor(item);
    job.total = job.timer;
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
      job = { piecesDone: 0, got: {}, queued: countCables() };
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
          addUp(job.got, stripWithResult(job.item, result));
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
