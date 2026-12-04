// The substation's wall-mounted control cabinet: a hinged steel panel (F opens and closes it) and behind it five
// coloured wires, each with a little Cyrillic tag. Look at a wire and press F to cut it. One of them is the office
// alarm's (alarm.wire; its tag says «СИГН.»): cut it and the siren stops; cut another and it goes BANG.
// No tool is needed (src/data/tools.js has nothing for wires). The cut itself is the depot's business (onCut),
// because in multiplayer it is the host who decides; here we only show what the alarm's state says.
import * as THREE from 'three';
import { CONTROLS } from '../data/controls.js';
import { WIRES, SUBSTATION as SUB } from '../data/officeAlarm.js';
import { showPrompt } from '../interact.js';
import { attachSound, playBuffer, isAudioReady } from '../audio/audio.js';
import { raidBuffer } from './sounds/raidSounds.js';
import { COL, mat, slab, put, canvasTex } from './depotOfficeParts.js';

const ray = new THREE.Raycaster();
const CENTER = new THREE.Vector2(0, 0);

let glowTex = null;
const glow = () => (glowTex ??= canvasTex(64, 64, (g) => {
  const grad = g.createRadialGradient(32, 32, 1, 32, 32, 31);
  grad.addColorStop(0, 'rgba(255,255,255,1)'); grad.addColorStop(0.4, 'rgba(255,255,255,0.45)'); grad.addColorStop(1, 'rgba(255,255,255,0)');
  g.fillStyle = grad; g.fillRect(0, 0, 64, 64);
}));
const addSprite = (parent, color, size, x, y, z) => {
  const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: glow(), color, transparent: true, opacity: 0, blending: THREE.AdditiveBlending, depthWrite: false }));
  s.scale.setScalar(size); s.position.set(x, y, z); s.visible = false;
  parent.add(s);
  return s;
};

// Cabinet size and place, in the hut's frame (x east, z north; the cabinet is on the inner north wall).
const CAB = { x: -0.15, y: 1.4, w: 0.9, h: 1.2, d: 0.25, zWall: SUB.size.z / 2 - SUB.wall };
const ROWS = [0.4, 0.2, 0, -0.2, -0.4];

/**
 * hut: the hut's group (local frame). world: where the hut stands (for the colliders and sounds).
 * Returns { solids, update(dt, alarm), applyTags(alarm), open }.
 */
export function buildPanel({ hut, scene, camera, isPlaying, onCut, bangAt }) {
  const front = CAB.zWall - CAB.d;                     // the cabinet's front plane
  const live = new THREE.Group();                      // everything here moves or changes: kept out of the merge
  live.userData.noMerge = true;
  hut.add(live);

  // the body: a hollow steel box on the wall (four sides, 0.25 deep) with a dark back plate and the terminal blocks
  const x0 = CAB.x - CAB.w / 2, x1 = CAB.x + CAB.w / 2, y0 = CAB.y - CAB.h / 2, y1 = CAB.y + CAB.h / 2, T = 0.04;
  slab(hut, COL.guardGreen, x0, x1, y1 - T, y1, front, CAB.zWall);
  slab(hut, COL.guardGreen, x0, x1, y0, y0 + T, front, CAB.zWall);
  slab(hut, COL.guardGreen, x0, x0 + T, y0, y1, front, CAB.zWall);
  slab(hut, COL.guardGreen, x1 - T, x1, y0, y1, front, CAB.zWall);
  slab(hut, COL.steel, x0, x1, y0, y1, CAB.zWall - 0.02, CAB.zWall);
  const zBack = CAB.zWall - 0.02;
  for (const dy of ROWS) for (const sx of [-1, 1]) put(hut, COL.concreteDark, 0.06, 0.09, 0.03, CAB.x + sx * 0.36, CAB.y + dy, zBack - 0.015);

  // the wires: left stub + middle (hidden when cut) + right stub, tag on the left one, a hit box to aim at
  const wires = WIRES.map((w, i) => {
    const y = CAB.y + ROWS[i], zf = zBack - 0.06;
    const colorMat = mat(w.color);
    const bar = (a, b) => put(live, colorMat, b - a, 0.045, 0.045, CAB.x + (a + b) / 2, y, zf);
    const left = bar(-0.34, 0.0), mid = bar(0.0, 0.2), right = bar(0.2, 0.34);
    const tips = [put(live, mat(0xc87533), 0.03, 0.03, 0.03, CAB.x + 0.0, y, zf), put(live, mat(0xc87533), 0.03, 0.03, 0.03, CAB.x + 0.2, y, zf)];
    tips.forEach((t) => (t.visible = false));
    // the tag: a little paper label hanging on the left stub (text drawn by applyTags)
    const tagCanvas = document.createElement('canvas');
    tagCanvas.width = 96; tagCanvas.height = 32;
    const tagTex = new THREE.CanvasTexture(tagCanvas);
    tagTex.magFilter = THREE.NearestFilter; tagTex.colorSpace = THREE.SRGBColorSpace;
    const tag = new THREE.Mesh(new THREE.PlaneGeometry(0.17, 0.057), new THREE.MeshLambertMaterial({ map: tagTex }));
    tag.rotation.y = Math.PI;                                // faces the room (-z)
    tag.position.set(CAB.x - 0.17, y - 0.002, zf - 0.03);
    live.add(tag);
    const hit = new THREE.Mesh(new THREE.BoxGeometry(0.68, 0.13, 0.08), new THREE.MeshBasicMaterial({ visible: false }));
    hit.position.set(CAB.x, y, zf);
    hit.userData.wire = i;
    live.add(hit);
    const spark = addSprite(live, 0xffe3a8, 0.5, CAB.x + 0.1, y, zf - 0.05);
    return { i, mid, tips, tagCanvas, tagTex, hit, spark, shownCut: false, sparkT: 0 };
  });

  // the hinged panel: hinged on its east edge, swings out into the room
  const hinge = new THREE.Group();
  hinge.position.set(CAB.x + CAB.w / 2 - 0.02, CAB.y, front - 0.015);
  live.add(hinge);
  const PW = CAB.w - 0.04, PH = CAB.h - 0.04;
  const panel = new THREE.Mesh(new THREE.BoxGeometry(PW, PH, 0.03), mat(COL.guardGreen));
  panel.position.set(-PW / 2, 0, 0);
  hinge.add(panel);
  slab(hinge, COL.yellow, -PW + 0.12, -PW + 0.26, 0.05, 0.19, -0.03, -0.015);       // a worn yellow warning sticker
  slab(hinge, COL.steel, -PW + 0.1, -PW + 0.14, -0.1, 0.1, -0.035, -0.015);          // the latch
  panel.userData.panel = true;
  let panelAngle = 0, panelWant = 0;                   // 0 = shut, -1.6 = open (swings towards the room: -z)

  // effects: a spark and a white flash for a wrong wire
  const flash = addSprite(hut, 0xffffff, 5, CAB.x, CAB.y, front - 0.4);
  const sound = { bang: null, small: null };
  const speak = (kind, name, volume) => {
    if (!isAudioReady()) return;
    sound[kind] ??= attachSound(bangAt, scene, { refDistance: kind === 'bang' ? 22 : 6 });
    playBuffer(sound[kind], raidBuffer(name), { volume });
  };

  let aimed = null;   // { kind: 'panel' } | { kind: 'wire', i }
  const hits = [panel, ...wires.map((w) => w.hit)];
  const setAim = (next) => {
    const same = (!next && !aimed) || (next && aimed && next.kind === aimed.kind && next.i === aimed.i && next.open === aimed.open);
    if (same) { aimed = next; return; }
    aimed = next;
    showPrompt(!next ? '' : next.kind === 'wire' ? `[${CONTROLS.use.label}] Przetnij przewód` : `[${CONTROLS.use.label}] ${next.open ? 'Zamknij szafkę' : 'Otwórz szafkę'}`);
  };

  window.addEventListener('keydown', (e) => {
    if (e.code !== CONTROLS.use.code || e.repeat || !aimed || !isPlaying()) return;
    if (aimed.kind === 'wire') onCut(aimed.i);
    else { panelWant = panelWant === 0 ? -1.6 : 0; speak('small', 'doorCreakSteel', 0.4); }
  });

  let flashT = 0;
  return {
    solids: [], // (the cabinet's collider is added by depotSubstation.js, in world coordinates)
    cabinetBox: { x0: CAB.x - CAB.w / 2, x1: CAB.x + CAB.w / 2, y0: CAB.y - CAB.h / 2, y1: CAB.y + CAB.h / 2, z0: front, z1: CAB.zWall },
    /** Redraw the tags from the alarm's roll (new raid, or a friend's picture). */
    applyTags(alarm) {
      for (const w of wires) {
        const g = w.tagCanvas.getContext('2d');
        g.fillStyle = '#cdb98a'; g.fillRect(0, 0, 96, 32);
        g.strokeStyle = '#5a4632'; g.lineWidth = 2; g.strokeRect(1, 1, 94, 30);
        g.fillStyle = '#26221b'; g.font = 'bold 17px monospace'; g.textAlign = 'center'; g.textBaseline = 'middle';
        g.fillText(alarm.tagText(w.i), 48, 17);
        w.tagTex.needsUpdate = true;
      }
    },
    /** Back to a fresh raid: wires whole, panel shut. */
    reset() {
      for (const w of wires) { w.shownCut = false; w.mid.visible = true; w.tips.forEach((t) => (t.visible = false)); w.spark.visible = false; w.sparkT = 0; }
      panelWant = 0; panelAngle = 0; hinge.rotation.y = 0; flash.visible = false; flashT = 0;
    },
    get open() { return panelAngle < -0.6; },
    /** Every frame: the panel, the cut wires (whoever cut them), the spark and flash. `onWrong` runs once per wrong wire shown cut. */
    update(dt, alarm, active, onWrong) {
      panelAngle += (panelWant - panelAngle) * Math.min(1, dt * 7);
      hinge.rotation.y = panelAngle;
      for (const w of wires) {
        if (alarm.cut[w.i] && !w.shownCut) {
          w.shownCut = true; w.mid.visible = false; w.tips.forEach((t) => (t.visible = true));
          w.sparkT = 0.3; w.spark.visible = true;
          if (w.i === alarm.wire) { speak('small', 'snip', 0.7); setTimeout(() => speak('small', 'zap', 0.4), 90); }
          else { speak('bang', 'bang', 1); setTimeout(() => speak('small', 'zap', 0.8), 60); flashT = SUB.wrongFlash; flash.visible = true; onWrong?.(w.i); }
        } else if (!alarm.cut[w.i] && w.shownCut) { w.shownCut = false; w.mid.visible = true; w.tips.forEach((t) => (t.visible = false)); }
        if (w.sparkT > 0) { w.sparkT -= dt; w.spark.material.opacity = Math.max(0, w.sparkT / 0.3) * (0.6 + Math.random() * 0.4); if (w.sparkT <= 0) w.spark.visible = false; }
      }
      if (flashT > 0) { flashT -= dt; flash.material.opacity = Math.max(0, flashT / SUB.wrongFlash); if (flashT <= 0) flash.visible = false; }

      // what the crosshair is on (wires only count with the panel open)
      if (!active || !isPlaying()) return setAim(null);
      ray.setFromCamera(CENTER, camera);
      ray.far = 2.2;
      const open = panelAngle < -0.6;
      const list = open ? hits.filter((h) => h === panel || !alarm.cut[h.userData.wire]) : [panel];
      const hit = ray.intersectObjects(list, false)[0];
      if (!hit) return setAim(null);
      setAim(hit.object === panel ? { kind: 'panel', open: panelWant !== 0 } : hit.object.userData.wire !== undefined ? { kind: 'wire', i: hit.object.userData.wire } : null);
    },
    clearAim() { setAim(null); },
  };
}
