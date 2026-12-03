// Shared look for cellar stations: a progress bar at the bottom while you
// work, and a message near the top when you're done.
import { METALS } from '../data/metals.js';

// colors: { text, border, fill }
export function createWorkUI(colors) {
  const box = document.createElement('div');
  box.style.cssText = 'position:fixed;left:50%;bottom:60px;transform:translateX(-50%);display:none;' +
    `color:${colors.text};font:bold 16px monospace;text-align:center;text-shadow:0 0 6px #000;pointer-events:none;`;
  box.innerHTML = `<div></div><div style="width:240px;height:6px;margin:6px auto 0;background:rgba(0,0,0,.5);border:1px solid ${colors.border}">` +
    `<div style="height:100%;width:0;background:${colors.fill}"></div></div>`;
  document.body.appendChild(box);
  const label = box.firstChild;
  const bar = box.lastChild.firstChild;

  const note = document.createElement('div');
  note.style.cssText = 'position:fixed;left:0;right:0;top:18%;text-align:center;display:none;' +
    'font:15px monospace;text-shadow:0 0 6px #000;pointer-events:none;';
  document.body.appendChild(note);
  let noteTimer = null;

  return {
    progress(text, share) {
      box.style.display = 'block';
      label.textContent = text;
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

// Polish needs the right word form: 1 kabel, 2–4 kable, 5+ kabli.
export function piecesWord(n) {
  if (n === 1) return 'kabel';
  const last = n % 10, lastTwo = n % 100;
  return last >= 2 && last <= 4 && (lastTwo < 12 || lastTwo > 14) ? 'kable' : 'kabli';
}

// "0.8 kg Miedź opalona, 0.5 kg Aluminium"
export function metalsText(metals) {
  return Object.entries(metals)
    .map(([id, kg]) => `${Math.round(kg * 10) / 10} kg ${METALS[id].name}`)
    .join(', ');
}
