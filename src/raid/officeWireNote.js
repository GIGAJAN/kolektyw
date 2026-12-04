// The faded wiring note that says which wire is the alarm's this raid (Russian + Polish). One shared
// picture, used by the sheet on the accounts-office desk and the one pinned in the substation;
// setNoteWire(i) redraws it when a new raid rolls another wire.
import * as THREE from 'three';
import { WIRES } from '../data/officeAlarm.js';

let canvas = null, tex = null;

export function wireNoteTexture() {
  if (!tex) {
    canvas = document.createElement('canvas');
    canvas.width = 192; canvas.height = 128;
    tex = new THREE.CanvasTexture(canvas);
    tex.magFilter = THREE.NearestFilter;   // crisp, low-poly
    tex.colorSpace = THREE.SRGBColorSpace;
    setNoteWire(0);
  }
  return tex;
}

export function setNoteWire(i) {
  if (!canvas) return;
  const w = WIRES[i];
  const g = canvas.getContext('2d');
  g.fillStyle = '#cdb98a'; g.fillRect(0, 0, 192, 128);                       // yellowed paper
  g.fillStyle = 'rgba(90,70,50,0.3)'; g.fillRect(0, 96, 192, 14); g.fillRect(150, 0, 42, 30);   // damp stains
  g.fillStyle = '#26221b'; g.textBaseline = 'top';
  g.font = 'bold 12px monospace'; g.fillText('ТП-12 · ЩИТ СИГНАЛИЗАЦИИ', 8, 8);
  g.fillRect(8, 24, 176, 1);
  g.font = 'bold 15px monospace'; g.fillText('Сигнализация —', 8, 36);
  g.font = 'bold 19px monospace'; g.fillText(`${w.ru} провод`, 8, 56);
  g.font = '12px monospace'; g.fillText(`Alarm: ${w.pl} przewód`, 8, 88);
  g.fillStyle = 'rgba(38,34,27,0.6)'; g.fillRect(8, 108, 70, 1); g.fillRect(100, 108, 50, 1);   // a scribbled signature
  tex.needsUpdate = true;
}
