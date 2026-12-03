// The map pinned on the cellar wall (#23): look at it and press E to open a
// hand-drawn region map with one pin per raid location. Click a pin to read
// about the place, then "Jedź" to travel there. Locations come from the
// registry (src/raid/locations.js); tier / blurb are optional fields.
import * as THREE from 'three';
import { ROOM } from './room.js';
import { createInteraction } from '../interact.js';
import { accessOf, tierOf, tripInfo } from './mapAccess.js';
import { travel } from '../ui/travelCard.js';
import { createGaragePanel } from './garagePanel.js';
import { createKomisariatPanel } from './komisariat.js';
import { openPanel, closePanel } from '../ui/uiLock.js';

const PAPER = '#cdb98a', INK = '#26221b', RUST = '#8a4a35', MOSS = '#8a9174', FOREST = '#4a4f3f', CREAM = '#e8dfc8', BRASS = '#e0b25a';
// Where each pin sits on the map (0-100 in both directions). New locations that
// aren't listed get the next free slot, so adding a raid never needs a change here.
const PIN_SPOTS = { building: [27, 66], depot: [66, 40] };
const FREE_SPOTS = [[18, 28], [48, 22], [82, 66], [40, 82], [86, 24], [12, 52], [58, 68]];
const SVG = 'http://www.w3.org/2000/svg';

function svgEl(tag, attrs = {}, text) {
  const e = document.createElementNS(SVG, tag);
  for (const [k, v] of Object.entries(attrs)) e.setAttribute(k, v);
  if (text !== undefined) e.textContent = text;
  return e;
}

// The paper map on the wall: yellowed sheet, pins and a bit of string between them.
export function createMapBoard() {
  const g = new THREE.Group();
  g.position.set(-1.2, 1.45, ROOM.d / 2 - 0.03);
  g.rotation.y = Math.PI; // faces into the room
  const mat = (color, rough = 1) => new THREE.MeshStandardMaterial({ color, roughness: rough });
  const add = (geo, m, x, y, z, rz = 0) => {
    const mesh = new THREE.Mesh(geo, m);
    mesh.position.set(x, y, z);
    mesh.rotation.z = rz;
    mesh.castShadow = mesh.receiveShadow = true;
    g.add(mesh);
    return mesh;
  };
  const box = (x, y, z) => new THREE.BoxGeometry(x, y, z);
  add(box(1.2, 0.86, 0.012), mat(0xcdb98a), 0, 0, 0);            // the sheet
  add(box(1.2, 0.03, 0.016), mat(0x5a4632, 0.9), 0, 0.445, 0);   // wooden top strip
  add(box(0.5, 0.05, 0.004), mat(0x8a9174), -0.2, -0.1, 0.008, 0.5); // river
  add(box(0.6, 0.012, 0.004), mat(0x2b2d27), 0.15, 0.1, 0.008, -0.35); // railway
  const pinMat = mat(0x8a4a35, 0.6);
  const pins = [[-0.3, -0.16], [0.2, 0.12], [-0.12, 0.2], [0.38, -0.2]];
  for (const [x, y] of pins) add(new THREE.SphereGeometry(0.02, 8, 6), pinMat, x, y, 0.02);
  const string = mat(0xe8dfc8);
  for (let i = 0; i < pins.length - 1; i++) {
    const [ax, ay] = pins[i], [bx, by] = pins[i + 1];
    const len = Math.hypot(bx - ax, by - ay);
    add(box(len, 0.004, 0.003), string, (ax + bx) / 2, (ay + by) / 2, 0.022, Math.atan2(by - ay, bx - ax));
  }
  return g;
}

// board: the 3D map. locations: the raid registry. goTo(id): travels there (main.js).
// isPlaying: false while paused. sfx: optional { shopOpen, shopFail }.
export function createLocationMap(camera, board, { locations, goTo, isPlaying, sfx = {} }) {
  const root = document.createElement('div');
  root.style.cssText = 'position:fixed;inset:0;z-index:20;display:none;align-items:center;justify-content:center;' +
    'background:rgba(8,7,5,.72);font:14px monospace;color:#e8dfc8;';
  root.innerHTML = `
    <div style="width:min(720px,96vw);max-height:94vh;overflow:auto;background:#26221b;border:2px solid #6b604c;border-radius:6px;padding:16px 18px;box-shadow:0 0 30px #000">
      <div style="font:bold 20px monospace;letter-spacing:2px;color:#e0b25a">MAPA OKOLICY</div>
      <div style="opacity:.7;margin:2px 0 10px">Wybierz miejsce na wyprawę.</div>
      <div data-map style="border:2px solid #5a4632;background:${PAPER}"></div>
      <div data-info style="min-height:92px;margin-top:10px"></div>
      <div data-garage></div>
      <div data-komisariat></div>
      <div style="display:flex;justify-content:flex-end;margin-top:8px" data-actions></div>
    </div>`;
  document.body.appendChild(root);
  const mapBox = root.querySelector('[data-map]');
  const info = root.querySelector('[data-info]');
  const garage = createGaragePanel(() => render(), sfx); // buying a vehicle unlocks pins
  root.querySelector('[data-garage]').appendChild(garage.el);
  const komisariat = createKomisariatPanel(() => render(), sfx); // paying off a militia summons
  root.querySelector('[data-komisariat]').appendChild(komisariat.el);
  const closeBtn = button('Wróć do piwnicy (Esc)', '#8a8170');
  root.querySelector('[data-actions]').appendChild(closeBtn);

  // Give every location a spot on the map.
  const spots = {};
  let free = 0;
  for (const loc of locations) spots[loc.id] = PIN_SPOTS[loc.id] ?? FREE_SPOTS[free++ % FREE_SPOTS.length];

  let isOpen = false;
  let selected = null;

  // The hand-drawn region: river, railway, forest blobs, then the pins.
  function drawMap() {
    const svg = svgEl('svg', { viewBox: '0 0 100 62', width: '100%', style: 'display:block' });
    svg.appendChild(svgEl('rect', { width: 100, height: 62, fill: PAPER }));
    svg.appendChild(svgEl('path', { d: 'M0 44 C20 38 30 52 50 44 S80 30 100 38', fill: 'none', stroke: MOSS, 'stroke-width': 3.2, 'stroke-linecap': 'round' }));
    svg.appendChild(svgEl('path', { d: 'M0 20 L100 34', fill: 'none', stroke: INK, 'stroke-width': 0.7, 'stroke-dasharray': '2 1.2' }));
    for (const [x, y, r] of [[8, 10, 5], [14, 14, 4], [86, 8, 6], [92, 14, 4], [48, 56, 5], [54, 52, 4]]) {
      svg.appendChild(svgEl('circle', { cx: x, cy: y, r, fill: FOREST, opacity: 0.55 }));
    }
    svg.appendChild(svgEl('rect', { x: 1, y: 1, width: 98, height: 60, fill: 'none', stroke: INK, 'stroke-width': 0.5 }));
    svg.appendChild(svgEl('text', { x: 4, y: 59, fill: INK, 'font-size': 2.6, 'font-family': 'monospace', opacity: 0.7 }, 'Dom (piwnica) ★'));
    svg.appendChild(svgEl('path', { d: 'M92 55 l1.5 -4 l1.5 4 z', fill: INK, opacity: 0.7 }));
    for (const loc of locations) {
      const [px, py] = spots[loc.id];
      const x = px, y = py * 0.62;
      const locked = accessOf(loc).locked || !!tripInfo(loc).blocked; // greyed: too far for the vehicle, or closed at this hour
      const g = svgEl('g', { style: 'cursor:pointer' });
      g.appendChild(svgEl('circle', { cx: x, cy: y, r: 6, fill: 'transparent' })); // easy to hit
      g.appendChild(svgEl('circle', { cx: x, cy: y, r: loc.id === selected ? 2.6 : 2, fill: locked ? INK : RUST, stroke: loc.id === selected ? BRASS : CREAM, 'stroke-width': 0.6 }));
      g.appendChild(svgEl('text', { x, y: y - 3.4, 'text-anchor': 'middle', fill: INK, 'font-size': 2.8, 'font-weight': 'bold', 'font-family': 'monospace' }, (locked ? '🔒 ' : '') + loc.name));
      g.addEventListener('click', () => { selected = loc.id; sfx.shopOpen?.(); render(); });
      svg.appendChild(g);
    }
    mapBox.replaceChildren(svg);
  }

  function drawInfo() {
    const loc = locations.find((l) => l.id === selected);
    info.replaceChildren();
    for (const b of root.querySelectorAll('[data-go]')) b.remove();
    if (!loc) {
      info.textContent = 'Kliknij pinezkę, żeby zobaczyć szczegóły miejsca.';
      info.style.opacity = '.75';
      return;
    }
    info.style.opacity = '1';
    const { locked, need } = accessOf(loc);
    const title = document.createElement('div');
    title.style.cssText = 'font:bold 16px monospace;color:#e0b25a';
    title.textContent = `${loc.name} · poz. ${tierOf(loc)}`;
    const blurb = document.createElement('div');
    blurb.style.cssText = 'margin:4px 0;opacity:.85';
    blurb.textContent = loc.blurb ?? '';
    const status = document.createElement('div');
    status.style.color = locked ? '#ff8a3c' : '#9fdc7a';
    status.textContent = locked ? `Zamknięte: potrzebujesz ${need}.` : (need ? `Dojedziesz tu: ${need}.` : 'Otwarte od początku.');
    const trip = tripInfo(loc);
    const when = document.createElement('div');
    when.style.cssText = 'margin-top:3px';
    when.textContent = `dojazd ${trip.minutes} min · na miejscu ok. ${trip.arrive}`;
    info.append(title, blurb, status, when);
    if (!locked && trip.blocked) {
      const why = document.createElement('div');
      why.style.color = '#ff8a3c';
      why.textContent = `Zamknięte teraz: ${trip.blocked}.`;
      info.append(why);
    }
    const stopped = locked || !!trip.blocked;
    const go = button('Jedź', BRASS);
    go.dataset.go = '1';
    go.disabled = stopped;
    go.style.opacity = stopped ? '.4' : '1';
    go.style.marginRight = '10px';
    go.addEventListener('click', () => {
      const t = tripInfo(loc); // the clock kept running while the map was open
      if (accessOf(loc).locked || t.blocked) { sfx.shopFail?.(); render(); return; }
      close();
      travel(`Droga na ${loc.name}`, t.minutes); // the drive takes time, and shows a card
      goTo(loc.id);
    });
    root.querySelector('[data-actions]').prepend(go);
  }

  function render() { drawMap(); drawInfo(); garage.render(); komisariat.render(); }

  function open() {
    if (isOpen) return;
    isOpen = true;
    sfx.shopOpen?.();
    openPanel('map'); // the panel takes the mouse
    render();
    root.style.display = 'flex';
  }
  function close() {
    isOpen = false;
    root.style.display = 'none';
    closePanel('map');
  }

  // While the map is open, keys don't reach the game (no walking behind it).
  const swallowKeys = (e) => {
    if (!isOpen) return;
    if (e.code === 'Escape' && e.type === 'keydown') close();
    e.stopImmediatePropagation();
  };
  window.addEventListener('keydown', swallowKeys, true);
  window.addEventListener('keyup', swallowKeys, true);
  closeBtn.addEventListener('click', close);

  const use = createInteraction(camera, board, { text: 'Mapa wypraw', maxDistance: 2.6, onUse: open });
  return {
    update() {
      if (isPlaying() && !isOpen) use.update();
      else use.reset();
    },
    reset() { use.reset(); close(); },
  };
}

function button(label, bg) {
  const b = document.createElement('button');
  b.textContent = label;
  b.style.cssText = `padding:6px 12px;cursor:pointer;color:#1d1a14;background:${bg};border:1px solid #8a6a2a;` +
    'border-radius:3px;font:bold 13px monospace;white-space:nowrap;';
  return b;
}
