// The scrap cart (#347, bought in the cellar shop): stands by your car on every raid.
// Grab it with the use key and push it; scrap picked up while it is near you goes onto
// it first (it does not weigh on your back). Its load comes home only if the cart is
// near the car when you leave; otherwise it is lost.
import * as THREE from 'three';
import { SCRAP_CART as C } from '../data/scrapCart.js';
import { CONTROLS } from '../data/controls.js';
import { ITEMS } from '../data/items.js';
import { addItem } from '../state.js';
import { showPrompt } from '../interact.js';
import { hasTool } from './tools.js';
import { createCartRattle } from './sounds/cartRattle.js';

const RUST = 0x5a3a26, STEEL = 0x2b2d27, RUBBER = 0x141414, PLANK = 0x5a4632; // moodboard palette
const mat = (c) => new THREE.MeshLambertMaterial({ color: c });
const box = (w, h, d, c, x, y, z) => { const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat(c)); m.position.set(x, y, z); return m; };

// Local -z is the front (pushed that way), +z is the handles.
function buildModel() {
  const g = new THREE.Group();
  g.add(box(0.7, 0.05, 1.0, RUST, 0, 0.38, -0.05));          // bed
  g.add(box(0.04, 0.22, 1.0, RUST, -0.33, 0.5, -0.05));      // sides
  g.add(box(0.04, 0.22, 1.0, RUST, 0.33, 0.5, -0.05));
  g.add(box(0.7, 0.22, 0.04, RUST, 0, 0.5, -0.55));          // front board
  g.add(box(0.7, 0.12, 0.04, RUST, 0, 0.45, 0.45));          // low back board
  for (const s of [-1, 1]) {
    const w = new THREE.Mesh(new THREE.CylinderGeometry(0.2, 0.2, 0.08, 10), mat(RUBBER));
    w.rotation.z = Math.PI / 2; w.position.set(s * 0.4, 0.2, -0.1); g.add(w);
    g.add(box(0.04, 0.04, 0.55, PLANK, s * 0.28, 0.58, 0.68)); // handles
  }
  g.add(box(0.8, 0.04, 0.04, STEEL, 0, 0.2, -0.1));          // axle
  const load = [];
  for (let i = 0; i < C.maxBoxes; i++) {
    const b = box(0.28, 0.14, 0.34, STEEL, (i % 2 ? 0.15 : -0.15), 0.48 + Math.floor(i / 2) * 0.14, -0.25 + (i % 2) * 0.25 + (i === 4 ? 0.1 : 0));
    b.rotation.y = i * 0.35; b.visible = false; g.add(b); load.push(b);
  }
  g.userData.load = load;
  return g;
}

function createHud() {
  const box = document.createElement('div');
  box.style.cssText = 'position:fixed;left:16px;top:92px;pointer-events:none;display:none;color:#ddd6c4;font:bold 14px monospace;text-shadow:0 0 6px #000;';
  box.innerHTML = `<div>🛒 <span></span></div><div style="width:150px;height:6px;margin-top:5px;background:rgba(0,0,0,.5);border:1px solid #6b604c;"><div style="height:100%;width:0;"></div></div>`;
  document.body.appendChild(box);
  const label = box.querySelector('span');
  const bar = box.lastElementChild.firstElementChild;
  return {
    set(kg) {
      const share = Math.min(1, kg / C.capacityKg);
      label.textContent = `${Math.round(kg * 10) / 10} / ${C.capacityKg} kg`;
      bar.style.width = `${share * 100}%`;
      bar.style.background = share >= 1 ? '#d9583b' : share > 0.75 ? '#e0a03a' : '#9fbf6a';
    },
    show(v) { box.style.display = v ? 'block' : 'none'; },
  };
}

const _p = new THREE.Vector3(), _d = new THREE.Vector3(), _fp = new THREE.Box3(), _ray = new THREE.Raycaster();
const _fpMin = new THREE.Vector3(), _fpMax = new THREE.Vector3(), CENTER = new THREE.Vector2(0, 0);

export function createScrapCart({ camera, player, scene, isActive }) {
  const model = buildModel();
  model.visible = false;
  scene.add(model);
  const hud = createHud();
  const rattle = createCartRattle({ model, scene });
  let rattleAt = 0;            // time of the last rattle update (the frame length is not passed to update())
  const pieces = []; // item ids on the cart
  let on = false, pushing = false, aimed = false, shown = false;
  let ctx = { car: null, colliders: [], groundAt: null };
  let lastX = 0, lastZ = 0;

  const kg = () => pieces.reduce((s, id) => s + ITEMS[id].weightKg, 0);
  const ground = (x, z) => ctx.groundAt?.(x, z) ?? 0;
  const near = () => on && Math.hypot(model.position.x - camera.position.x, model.position.z - camera.position.z) <= C.nearM;
  const sync = () => {
    hud.set(kg());
    const n = Math.min(C.maxBoxes, Math.ceil(kg() / C.kgPerBox - 1e-9));
    model.userData.load.forEach((b, i) => { b.visible = i < n; });
  };

  // Does the cart (axis-aligned footprint of its rotated rectangle) overlap a wall?
  function blocked(x, z, yaw) {
    const s = Math.abs(Math.sin(yaw)), c = Math.abs(Math.cos(yaw));
    const hx = (C.width * c + C.length * s) / 2, hz = (C.width * s + C.length * c) / 2;
    const y0 = ground(x, z) + C.lift;
    _fp.set(_fpMin.set(x - hx, y0, z - hz), _fpMax.set(x + hx, y0 + C.height, z + hz));
    for (const b of ctx.colliders) if (b.intersectsBox(_fp)) return true;
    return false;
  }

  function park(x, z, yaw) {
    model.position.set(x, ground(x, z), z);
    model.rotation.set(0, yaw, 0);
  }

  function release() {
    if (!pushing) return;
    pushing = false;
    player.setPushing?.(false);
    showPrompt('');
    aimed = false;
  }

  function grab() {
    if (!on || pushing || !isActive()) return;
    pushing = true;
    player.setPushing?.(true, C.pushSpeedMul, () => kg() / C.capacityKg);
    lastX = camera.position.x; lastZ = camera.position.z;
    showPrompt(`[${CONTROLS.use.label}] Puść wózek`);
  }

  window.addEventListener('keydown', (e) => {
    if (e.code !== CONTROLS.use.code || e.repeat || !on || !isActive()) return;
    if (pushing) release();
    else if (aimed) { grab(); }
  });

  return {
    // Every time you enter: empty cart, standing beside the car (if you own it).
    onEnter({ car, colliders, groundAt }) {
      release();
      ctx = { car, colliders, groundAt };
      pieces.length = 0;
      on = hasTool('scrap_cart');
      model.visible = on;
      hud.show(on);
      sync();
      if (!on || !car) return;
      car.getWorldPosition(_p);
      car.getWorldDirection(_d); // the car's own front; the side of it is where we park
      const side = new THREE.Vector3(-_d.z, 0, _d.x);
      const yaw = Math.atan2(-_d.x, -_d.z);
      // Try the right side, the left, then behind the car: the first spot that is not inside a wall.
      for (const [dx, dz] of [[side.x, side.z], [-side.x, -side.z], [-_d.x, -_d.z], [_d.x, _d.z]]) {
        const x = _p.x + dx * C.parkOffsetM, z = _p.z + dz * C.parkOffsetM;
        if (!blocked(x, z, yaw)) { park(x, z, yaw); return; }
      }
      park(_p.x + side.x * C.parkOffsetM, _p.z + side.z * C.parkOffsetM, yaw);
    },
    update() {
      const nowMs = performance.now();
      const dt = Math.min(0.1, Math.max(0.001, (nowMs - rattleAt) / 1000));
      const spd = pushing ? Math.hypot(camera.position.x - lastX, camera.position.z - lastZ) / dt : 0; // before lastX is refreshed below
      rattleAt = nowMs;
      rattle.update(dt, { pushing, speed: spd, load: Math.min(1, kg() / C.capacityKg) });
      if (!on) return;
      if (pushing) {
        if (!isActive()) { release(); return; }
        if (player.isCrouching?.() || player.isProne?.() || player.isClimbing?.() || player.isVaulting?.() || player.isHiding?.()) { release(); return; }
        camera.getWorldDirection(_d); _d.y = 0;
        if (_d.lengthSq() > 1e-6) {
          _d.normalize();
          const yaw = Math.atan2(-_d.x, -_d.z);
          const x = camera.position.x + _d.x * C.offsetM, z = camera.position.z + _d.z * C.offsetM;
          if (blocked(x, z, yaw)) { camera.position.x = lastX; camera.position.z = lastZ; } // wall: you stop, the cart too
          else park(x, z, yaw);
        }
        lastX = camera.position.x; lastZ = camera.position.z;
        if (!shown) { showPrompt(`[${CONTROLS.use.label}] Puść wózek`); shown = true; }
        return;
      }
      shown = false;
      // Looking at the parked cart from close by: offer to grab it.
      let now = false;
      if (isActive() && Math.hypot(model.position.x - camera.position.x, model.position.z - camera.position.z) < C.grabM + 1) {
        _ray.setFromCamera(CENTER, camera);
        _ray.far = C.grabM;
        now = _ray.intersectObject(model, true).length > 0;
      }
      if (now !== aimed) showPrompt(now ? `[${CONTROLS.use.label}] Chwyć wózek` : '');
      aimed = now;
    },
    // Scrap goes onto the cart first while it is near you; the bag takes the rest.
    wrap(bag) {
      const onCart = (id) => near() && kg() + ITEMS[id].weightKg <= C.capacityKg + 1e-9;
      return {
        ...bag,
        fits: (id) => onCart(id) || bag.fits(id),
        add(id) {
          if (onCart(id)) { pieces.push(id); sync(); return 'cart'; }
          return bag.add(id);
        },
      };
    },
    // Driving off: returns what the cart brings home and whether it was left behind with a load.
    settle({ failed }) {
      if (!on) return { left: false };
      let homeOk = !failed;
      if (homeOk && !pushing && ctx.car) {
        ctx.car.getWorldPosition(_p);
        homeOk = Math.hypot(model.position.x - _p.x, model.position.z - _p.z) <= C.carHomeM;
      }
      const had = pieces.length > 0;
      if (homeOk) for (const id of pieces) addItem(id, 1);
      pieces.length = 0;
      sync();
      return { left: had && !homeOk && !failed };
    },
    // Leaving the place: let go, hide the HUD line and the prompt.
    onLeave() { release(); rattle.stop(); if (aimed) showPrompt(''); aimed = false; hud.show(false); },
    isPushing: () => pushing,
    kg,
  };
}
