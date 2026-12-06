// Signs of the station zone (#306): one small canvas picture with every board on it (station name, clock, ticket window,
// timetable, notices, track diagram), so all of them share ONE material and merge into a few draws.
// Every text is invented (palette: dirty cream plate #b5b1a0, black #1e1d1b, faded tin #cdb98a, rust #5a3a26).
import * as THREE from 'three';

const W = 1024, H = 512;
// name: [x, y, w, h] in the picture, in pixels
const RECTS = {
  name: [0, 0, 512, 80], clock: [512, 0, 128, 128], kassa: [0, 80, 256, 64], dsp: [256, 80, 256, 64], timetable: [640, 0, 256, 192],
  waiting: [0, 144, 256, 64], notice: [256, 144, 256, 128], diagram: [512, 192, 320, 160], post: [0, 208, 256, 64],
};

let material = null;
function atlasMaterial() {
  if (material) return material;
  const c = document.createElement('canvas');
  c.width = W; c.height = H;
  const g = c.getContext('2d');
  g.fillStyle = '#2b2d27'; g.fillRect(0, 0, W, H);
  const font = (px) => `bold ${px}px "DejaVu Sans", Arial, sans-serif`;
  const rust = (r) => { // rust blotches and streaks so no plate is clean
    g.fillStyle = 'rgba(90,58,38,0.35)';
    for (let i = 0; i < 9; i++) g.fillRect(r[0] + ((i * 97) % r[2]), r[1] + ((i * 53) % r[3]), 5 + (i * 7) % 14, 3 + (i * 5) % 9);
    g.fillStyle = 'rgba(30,29,27,0.25)';
    for (let i = 0; i < 5; i++) g.fillRect(r[0] + ((i * 61 + 20) % r[2]), r[1], 2, 8 + (i * 13) % 26);
  };
  const plate = (n, bg, fg, text, px) => {
    const r = RECTS[n];
    g.fillStyle = bg; g.fillRect(...r);
    g.strokeStyle = fg; g.lineWidth = 3; g.strokeRect(r[0] + 5, r[1] + 5, r[2] - 10, r[3] - 10);
    g.fillStyle = fg; g.font = font(px); g.textAlign = 'center'; g.textBaseline = 'middle';
    g.fillText(text, r[0] + r[2] / 2, r[1] + r[3] / 2 + 2, r[2] - 24);
    rust(r);
  };
  plate('name', '#b5b1a0', '#1e1d1b', 'ТИХИЙ ЛОГ', 54);
  plate('kassa', '#cdb98a', '#1e1d1b', 'КАССА', 38);
  plate('dsp', '#cdb98a', '#1e1d1b', 'ДЕЖУРНЫЙ ПО СТАНЦИИ', 21);
  plate('waiting', '#cdb98a', '#1e1d1b', 'ЗАЛ ОЖИДАНИЯ', 30);
  plate('post', '#b5b1a0', '#1e1d1b', 'ПОСТ ЭЦ', 38);
  // The clock: stopped at ten to four.
  let r = RECTS.clock;
  g.fillStyle = '#b5b1a0'; g.fillRect(...r);
  g.fillStyle = '#e8dfc8'; g.beginPath(); g.arc(r[0] + 64, r[1] + 64, 56, 0, 7); g.fill();
  g.strokeStyle = '#1e1d1b'; g.lineWidth = 5; g.stroke();
  g.lineWidth = 3;
  for (let i = 0; i < 12; i++) { const a = i * Math.PI / 6; g.beginPath(); g.moveTo(r[0] + 64 + Math.sin(a) * 46, r[1] + 64 - Math.cos(a) * 46); g.lineTo(r[0] + 64 + Math.sin(a) * 53, r[1] + 64 - Math.cos(a) * 53); g.stroke(); }
  g.lineWidth = 6; g.beginPath(); g.moveTo(r[0] + 64, r[1] + 64); g.lineTo(r[0] + 64 - 26, r[1] + 64 + 22); g.stroke();   // hour hand
  g.lineWidth = 4; g.beginPath(); g.moveTo(r[0] + 64, r[1] + 64); g.lineTo(r[0] + 64 - 6, r[1] + 64 - 44); g.stroke();   // minute hand
  // Timetable: a faded sheet in a frame, lines of invented trains.
  r = RECTS.timetable;
  g.fillStyle = '#cdb98a'; g.fillRect(...r);
  g.fillStyle = '#1e1d1b'; g.font = font(20); g.textAlign = 'center'; g.fillText('РАСПИСАНИЕ', r[0] + 128, r[1] + 20);
  g.font = '14px monospace'; g.textAlign = 'left';
  ['06:12  Липовск', '09:40  Тихий Лог — Мост', '13:05  Липовск', '16:50  ----', '19:30  Мост', '22:15  отменён'].forEach((t, i) => g.fillText(t, r[0] + 12, r[1] + 52 + i * 22));
  rust(r);
  // A notice with lines of "text" and one stamp.
  r = RECTS.notice;
  g.fillStyle = '#b5b1a0'; g.fillRect(...r);
  g.fillStyle = '#1e1d1b'; g.font = font(17); g.textAlign = 'center'; g.fillText('ОБЪЯВЛЕНИЕ', r[0] + 128, r[1] + 22);
  g.fillStyle = 'rgba(30,29,27,0.55)';
  for (let i = 0; i < 7; i++) g.fillRect(r[0] + 14, r[1] + 40 + i * 12, 160 + (i * 37) % 80, 4);
  g.strokeStyle = '#5a3a26'; g.lineWidth = 3; g.strokeRect(r[0] + 170, r[1] + 84, 62, 30);
  rust(r);
  // The track diagram of the signal box: a dark panel, a main line, a loop and a small lamp for each section.
  r = RECTS.diagram;
  g.fillStyle = '#26221b'; g.fillRect(...r);
  g.strokeStyle = '#cdb98a'; g.lineWidth = 4;
  const gy = r[1] + 50, ly = r[1] + 90, gx = r[0];
  g.beginPath(); g.moveTo(gx + 10, gy); g.lineTo(gx + 310, gy); g.stroke();
  g.beginPath(); g.moveTo(gx + 60, gy); g.lineTo(gx + 90, ly); g.lineTo(gx + 230, ly); g.lineTo(gx + 260, gy); g.stroke();
  g.beginPath(); g.moveTo(gx + 100, ly); g.lineTo(gx + 130, r[1] + 128); g.lineTo(gx + 250, r[1] + 128); g.stroke();
  const lamps = [[gx + 30, gy, '#d9583b'], [gx + 140, gy, '#3d5a3a'], [gx + 290, gy, '#3d5a3a'], [gx + 150, ly, '#d9583b'], [gx + 190, r[1] + 128, '#e0b25a']];
  for (const [x, y, col] of lamps) { g.fillStyle = col; g.fillRect(x - 5, y - 5, 10, 10); }
  g.fillStyle = '#cdb98a'; g.font = '13px monospace'; g.textAlign = 'left';
  g.fillText('I', gx + 150, gy - 12); g.fillText('II', gx + 150, ly - 8); g.fillText('3', gx + 120, r[1] + 120);
  rust(r);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.magFilter = THREE.NearestFilter;
  material = new THREE.MeshLambertMaterial({ map: tex });
  return material;
}

const ROT = { '+z': 0, '-z': Math.PI, '+x': Math.PI / 2, '-x': -Math.PI / 2 };
/** A flat board from the picture, w x h metres, centre (cx, cy, cz), looking along `face` (+z, -z, +x or -x). */
export function sign(zone, name, cx, cy, cz, w, h, face) {
  const [rx, ry, rw, rh] = RECTS[name];
  const geo = new THREE.PlaneGeometry(w, h);
  const uv = geo.attributes.uv;
  for (let i = 0; i < uv.count; i++) uv.setXY(i, (rx + uv.getX(i) * rw) / W, 1 - (ry + (1 - uv.getY(i)) * rh) / H);
  const m = new THREE.Mesh(geo, atlasMaterial());
  m.position.set(cx, cy, cz);
  m.rotation.y = ROT[face];
  zone.group.add(m);
  return m;
}
