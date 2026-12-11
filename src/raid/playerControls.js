// First-person controls: click to grab the mouse, WASD to walk, Shift to run,
// C to crouch, V to lie down and crawl, Space to jump, mouse to look around, Esc to let go. Walls and
// big objects stop you; anything low enough you step or jump up onto.
// If the mouse can't be grabbed, you look around by dragging instead.
import * as THREE from 'three';
import { PointerLockControls } from 'three/addons/controls/PointerLockControls.js';
import { PLAYER, HANDS } from '../data/player.js';
import { createPauseMenu } from '../ui/pauseMenu.js';
import { connectUiLock, isPanelOpen, msSinceExit, noteExit, softExitRecent } from '../ui/uiLock.js';
import { COLORS } from '../ui/menuKit.js';
import { reportMovement, reportLanding } from './stealth.js';
import { SLOW_WALK, FALL, NOISE } from '../data/stealth.js';
import { settings } from '../ui/settings.js';
import { WATER } from '../data/water.js';
import { ropeReachM } from '../cellar/crafting.js'; // rope ladder (#342): the boost ledge becomes a one-person climb
import { sampleWater, WATER_NOW, byDepth, createWaterTint } from './water.js';

const KEYS = {
  forward: ['KeyW', 'ArrowUp'],
  back: ['KeyS', 'ArrowDown'],
  left: ['KeyA', 'ArrowLeft'],
  right: ['KeyD', 'ArrowRight'],
  run: ['ShiftLeft', 'ShiftRight'],
  slow: ['AltLeft', 'AltRight'],
};

// colliders: a list of THREE.Box3 the player can't walk into.
export function createPlayerControls(camera, colliders) {
  const controls = new PointerLockControls(camera, document.body);
  // Read live, so the settings screen (src/ui/settings.js) can change the sensitivity while playing.
  Object.defineProperty(controls, 'pointerSpeed', { get: () => PLAYER.mouseSensitivity, set() {} });
  camera.position.y = PLAYER.eyeHeight;

  const pressed = new Set();
  const isDown = (action) => KEYS[action].some((code) => pressed.has(code));
  // Standing on: the floor (0) or the top of a crate. feetY = where your feet are.
  let feetY = 0, vy = 0, grounded = true, crouch = false, eye = PLAYER.eyeHeight;
  let prone = false;                // V: lying down (#147)
  let cartLoadFn = null;           // while pushing: how full the cart is (0..1), for its rattle noise
  let pushMul = 0;                  // pushing the scrap cart (#347): 0 = not, else the speed multiplier
  let under = false;                // something solid right over your head (a wagon): you're in its shadow
  let climb = null;                 // the ladder you're on (#148): { base, top, exit }; exit null = a pole, nowhere to step off
  let slide = null;                 // C while sprinting (#262): { dx, dz, t, release } direction is locked at the start
  let roll = 0;                     // camera tilt during a slide (radians)
  let lastRunning = false;          // were you sprinting last frame (so C can start a slide)
  let vault = null;                 // climbing over a sill or fence (#150): { from, to, h, t }
  let ledge = null;                 // pulling yourself up onto a ledge (#260): { from, to, feet0, top, eye0, stand, time, t, noise }
  let launchY = 0;                  // where your feet left the ground: the ledge reach counts from here, not from mid-jump
  let ledgeRest = 0;                // a moment after a climb before Space grabs the next edge
  const spaceActions = [];          // others that may take a Space press first (a window to climb through, vaults.js)
  let peeking = false;              // looking through a keyhole (src/raid/keyhole.js): body frozen, the view is someone else's
  let hidden = null;                // inside a hiding spot (#152): { spot, onLeave }
  let outdoors = false;             // set per place: up high outdoors you stand out against the sky
  let stamina = 1, winded = false; // winded: ran dry, no sprint until it refills a bit
  let load = 0;                     // 0..1 how full your bag is (set by the raid)
  let ceiling = Infinity;           // the room's ceiling height (set per place by views.js)
  let storey = 0;                   // floor-to-floor height in buildings with upper floors (0 = one floor)
  let wade = 0;                     // felt water depth at your feet (eased, see data/water.js)
  let terrainFn = null;             // (x, z) -> ground height or null: ditches and the like (set per place)
  const waterTint = createWaterTint();
  let injuries = 0;                 // hurt legs this raid (falls, #146): each one slows you down
  let peakY = 0;                    // the highest your feet got in this jump or fall
  let lean = 0;                     // -1 left .. 1 right (hold Q / E)
  let leanFwd = 0;                  // 0..1 head forward (hold Q / E and W)
  const leanOff = new THREE.Vector3(); // how far your head is moved sideways right now
  const vel = new THREE.Vector2();  // how fast you're actually moving (x, z), eased towards where you want to go
  window.addEventListener('keydown', (e) => {
    pressed.add(e.code);
    if (e.code.startsWith('Alt')) e.preventDefault(); // Alt = slow walk, not the browser's menu
    if (!isActive() || e.repeat || climb || vault || ledge || hidden || peeking || pushMul) return; // on a ladder only W / S count; pushing the cart: no crouch, lying, jump or slide
    // Getting up needs room above you: under a wagon you have to crawl out first.
    if (e.code === 'KeyV' && grounded) {
      if (!prone) { prone = true; crouch = false; }
      else if (roomFor(PLAYER.eyeHeight)) prone = false;
      else if (roomFor(PLAYER.crouchEyeHeight)) { prone = false; crouch = true; }
      return;
    }
    if (e.code === 'KeyC') {
      if (!prone && !crouch && grounded && lastRunning && !winded && stamina >= PLAYER.slideStamina && vel.lengthSq() > 1) {
        const v = vel.length();
        slide = { dx: vel.x / v, dz: vel.y / v, t: 0, release: false };
        stamina -= PLAYER.slideStamina;
        crouch = true; lean = 0;
        return;
      }
      if (prone) { if (roomFor(PLAYER.crouchEyeHeight)) { prone = false; crouch = true; } return; }
      if (crouch && !settings.crouchHold && !roomFor(PLAYER.eyeHeight)) return; // no room to stand
      crouch = settings.crouchHold ? true : !crouch; // toggle (default) or hold (Settings)
    }
    if (e.code === 'Space') {
      e.preventDefault();
      if (prone) { if (roomFor(PLAYER.eyeHeight)) prone = false; return; } // Space gets you up, not a jump
      if (grounded && spaceActions.some((fn) => fn())) return; // aiming at a window or fence: climb through it
      if (grounded && tryLedge()) return; // an edge in front of you: climb it instead of jumping
      if (grounded) { launchY = feetY; vy = PLAYER.jumpSpeed * (1 - PLAYER.loadJump * load) * byDepth(WATER.jump, wade); grounded = false; crouch = false; }
    }
  });
  window.addEventListener('keyup', (e) => {
    if (e.code !== 'KeyC' || !settings.crouchHold) return;
    if (slide) slide.release = true; // stand up when the slide is over, not in the middle of it
    else if (roomFor(PLAYER.eyeHeight)) crouch = false;
  });
  // Would your head fit here at this eye height? (nothing between your knees and your eyes)
  const roomFor = (eyeH) => !isBlocked(camera.position.x - leanOff.x, camera.position.z - leanOff.z, colliders, feetY, eyeH);
  window.addEventListener('keyup', (e) => pressed.delete(e.code));
  window.addEventListener('blur', () => pressed.clear()); // don't keep walking after alt-tab

  const overlay = createPauseMenu(); // Wznów / Ustawienia / Menu główne (src/ui/pauseMenu.js)
  const crosshair = createCrosshair();
  const staminaBar = createStaminaBar();
  const hint = document.getElementById('hint');
  const lockedHint = hint?.textContent ?? '';
  // Who has the mouse (src/ui/uiLock.js):
  //  - game: grabbed (controls.isLocked) or drag mode            -> playing, no overlay
  //  - a panel is open                                            -> no pause screen, the panel has the mouse
  //  - grab 'pending': we just asked for the mouse back           -> no pause screen for a moment
  //  - grab 'soft': the browser refused after a panel closed      -> small "kliknij" hint, no pause screen
  //  - otherwise (Esc, alt-tab, lock lost)                        -> pause screen, always
  let grabState = 'idle', fromOverlay = false, grabTimer = 0;
  const softHint = document.createElement('div');
  softHint.textContent = 'KLIKNIJ, ŻEBY GRAĆ DALEJ';
  softHint.style.cssText = `position:fixed;left:50%;bottom:14%;transform:translateX(-50%);z-index:4;display:none;pointer-events:none;
    padding:6px 14px;background:rgba(10,10,8,.7);color:${COLORS.text};font:12px monospace;letter-spacing:2px;`;
  document.body.appendChild(softHint);
  const playingNow = () => controls.isLocked || dragMode;
  const refresh = () => {
    const panels = isPanelOpen();
    const playing = playingNow() && !panels;
    const hidden = playingNow() || panels || grabState !== 'idle';
    overlay.style.display = hidden ? 'none' : 'flex';
    softHint.style.display = grabState === 'soft' && !playingNow() && !panels ? 'block' : 'none';
    crosshair.style.display = playing ? 'block' : 'none';
    if (!playing) pressed.clear();
  };
  const show = refresh;

  // Some places (embedded previews, some browsers) refuse to grab the mouse.
  // Then we fall back to "drag mode": hold the mouse button and drag to look.
  let dragMode = false;
  const startDragMode = () => {
    if (controls.isLocked || dragMode) return;
    dragMode = true;
    grabState = 'idle';
    if (hint) hint.textContent = 'WASD – chodzenie · przeciągnij myszą – rozglądanie · Esc – pauza';
    refresh();
  };
  const stopDragMode = () => {
    dragMode = false;
    if (hint) hint.textContent = lockedHint;
    refresh();
  };

  // Ask for the mouse. The browser may say no: right after you pressed Esc it refuses for about a second,
  // and without a click or key press it refuses always. Chrome answers with a promise, others with an event.
  const grabFailed = () => {
    if (grabState !== 'pending') return; // already handled (promise and event both report a refusal)
    clearTimeout(grabTimer);
    grabState = 'idle';
    if (playingNow() || isPanelOpen()) { refresh(); return; }
    if (fromOverlay) {
      // Refused right after Esc: stay on the pause screen, try again on the next click. Refused any
      // other time: this place never allows it, so look around by dragging.
      if (msSinceExit() > 1500) { startDragMode(); return; }
    } else grabState = 'soft';
    refresh();
  };
  const grab = (fromPauseScreen) => {
    if (controls.isLocked || dragMode || isPanelOpen()) return;
    fromOverlay = fromPauseScreen;
    grabState = 'pending';
    refresh();
    try {
      // Ask directly (not controls.lock()) so a refusal can be caught quietly.
      document.body.requestPointerLock()?.catch?.(grabFailed);
    } catch {
      grabFailed();
    }
    clearTimeout(grabTimer);
    grabTimer = setTimeout(() => { if (!controls.isLocked) grabFailed(); }, 700);
  };
  connectUiLock({
    change: () => { if (isPanelOpen()) { clearTimeout(grabTimer); grabState = 'idle'; } refresh(); },
    regrab: () => grab(false), // a panel closed: take the mouse back, no pause screen
  });

  // Three.js prints a red console error when the grab is refused; we handle it
  // ourselves, so switch that off to keep the console clean for testing.
  document.removeEventListener('pointerlockerror', controls._onPointerlockError);
  document.addEventListener('pointerlockerror', grabFailed);
  overlay.addEventListener('click', () => grab(true));
  // The small hint: any click grabs the mouse again.
  window.addEventListener('mousedown', () => { if (grabState === 'soft' && !playingNow() && !isPanelOpen()) grab(false); });
  controls.addEventListener('lock', () => { clearTimeout(grabTimer); dragMode = false; grabState = 'idle'; refresh(); });
  controls.addEventListener('unlock', () => {
    // Esc, alt-tab, a panel opening or fullscreen. Fullscreen drops the grab by itself: that is no pause.
    noteExit();
    grabState = !isPanelOpen() && softExitRecent() ? 'soft' : 'idle';
    refresh();
  });
  window.addEventListener('keydown', (e) => { if (e.code === 'Escape' && dragMode && !isPanelOpen()) stopDragMode(); });
  // Safety net: never a free cursor with a frozen camera. If the state ever drifts, the pause screen comes back.
  setInterval(refresh, 500);

  const look = new THREE.Euler(0, 0, 0, 'YXZ');
  let dragging = false;
  window.addEventListener('mousedown', () => { dragging = dragMode; });
  window.addEventListener('mouseup', () => { dragging = false; });
  window.addEventListener('mousemove', (e) => {
    if (!dragging) return;
    look.setFromQuaternion(camera.quaternion);
    look.y -= e.movementX * 0.004 * PLAYER.mouseSensitivity;
    look.x -= e.movementY * 0.004 * PLAYER.mouseSensitivity;
    look.x = Math.max(-1.5, Math.min(1.5, look.x)); // don't flip upside down
    camera.quaternion.setFromEuler(look);
  });

  // Tilt the view towards a side lean without touching yaw / pitch (mouse look reads the z back and keeps it).
  function setRoll(r) {
    look.setFromQuaternion(camera.quaternion);
    if (Math.abs(look.z - r) < 1e-6) return;
    look.z = r;
    camera.quaternion.setFromEuler(look);
  }

  const forward = new THREE.Vector3();
  const side = new THREE.Vector3();
  const step = new THREE.Vector3();
  let bobTime = 0;
  let bob = 0;
  let baseFov = 0;   // the camera's normal FOV, captured once (sprint widens it from here)
  let landDip = 0;   // camera squat after landing, springs back to 0

  // How the player moved last frame; guards listen for this (standing still is silent).
  let lastMove = { moving: false, running: false };

  function update(dt) {
    if (!isActive()) return;
    if (peeking) return; // frozen at the door (keyhole.js moves nothing of yours)
    dt = Math.min(dt, 0.05); // after a lag spike, don't teleport through a wall
    camera.position.sub(leanOff); // move from where your body is, not where your head leans
    // Slide tilt: eased here, put on the camera together with the lean tilt (setRoll, below), so the two add up.
    const wantRoll = slide && !climb && !vault && !ledge && !hidden ? PLAYER.slideTilt : 0;
    roll += (wantRoll - roll) * Math.min(1, dt * 10);
    if (climb) { climbStep(dt); return; }
    if (vault) { vaultStep(dt); return; }
    if (ledge) { ledgeStep(dt); return; }
    if (hidden) { hideStep(dt); return; }

    // Q / E held: W, A, D lean your head instead of walking (not while prone).
    const leaning = !prone && (pressed.has('KeyQ') || pressed.has('KeyE'));
    const ahead = leaning ? 0 : (isDown('forward') ? 1 : 0) - (isDown('back') ? 1 : 0);
    const strafe = leaning ? 0 : (isDown('right') ? 1 : 0) - (isDown('left') ? 1 : 0);

    camera.getWorldDirection(forward);
    forward.y = 0;
    forward.normalize();
    side.crossVectors(forward, camera.up).normalize();
    step.set(0, 0, 0).addScaledVector(forward, ahead).addScaledVector(side, strafe);

    const wants = step.lengthSq() > 0;
    // The slide ends after its time, or when you jump. Then you are crouched, or lying if a wagon is still over you.
    if (slide && (slide.t >= PLAYER.slideTime || !grounded)) endSlide();
    // Sprinting uses stamina; run dry and you can't sprint until it has refilled a bit.
    if (winded && stamina >= PLAYER.sprintAgainAt) winded = false;
    const low = crouch || prone;
    const slow = !low && isDown('slow'); // hold Alt: quieter than walking, still standing
    const running = !pushMul && !slide && wants && isDown('run') && !low && !slow && !winded;
    // Wading: the real depth at your feet, followed smoothly so the slow-down never jerks.
    wade += (sampleWater(camera.position.x, camera.position.z, feetY) - wade) * Math.min(1, dt * WATER.easeIn);
    if (wade < 0.002) wade = 0;
    const wet = wade > 0 ? Math.min(1, wade / 0.3) : 0;   // 0..1: how deep (1 = knee-deep)
    if (running) {
      stamina = Math.max(0, stamina - dt / PLAYER.sprintSeconds * (1 + WATER.runStamina * wet));
      if (stamina === 0) winded = true;
    } else {
      stamina = Math.min(1, stamina + dt / (wants && !low ? PLAYER.refillWalking : PLAYER.refillStill));
    }
    // Where you want to go, at what speed (a heavy bag slows you down)...
    const slideK = slide ? slide.t / PLAYER.slideTime : 0;
    const speed = slide ? THREE.MathUtils.lerp(PLAYER.slideSpeed, PLAYER.crouchSpeed, 1 - (1 - slideK) * (1 - slideK)) * (1 - PLAYER.loadSlow * load)
      : (prone ? PLAYER.proneSpeed : crouch ? PLAYER.crouchSpeed : running ? PLAYER.runSpeed : slow ? SLOW_WALK.speed : PLAYER.walkSpeed)
      * (pushMul || 1) * (1 - PLAYER.loadSlow * load) * Math.max(0.3, 1 - FALL.slowPerInjury * injuries) // a heavy bag, a hurt leg
      * (wade > 0 ? byDepth(WATER.slow, wade) * (running ? WATER.runExtra : 1) : 1);       // wading
    if (slide) { // locked direction, straight from the speed curve (no easing: it is momentum)
      slide.t += dt;
      step.set(slide.dx, 0, slide.dz).multiplyScalar(speed);
      vel.set(step.x, step.z);
    } else if (wants) step.normalize().multiplyScalar(speed);
    // ...and you ease into it and out of it, so the body has some weight.
    const ease = (1 - Math.exp(-dt / (wants ? PLAYER.speedUpTime : PLAYER.slowDownTime))) * (grounded ? 1 : PLAYER.airControl); // in the air you steer, but can't turn on a dime
    if (!slide) { vel.x += (step.x - vel.x) * ease; vel.y += (step.z - vel.y) * ease; }
    const moving = vel.lengthSq() > 0.04;
    lastMove = { moving, running };
    lastRunning = running;
    // Holding Space against an edge (walking into it, or mid-jump): grab it and pull yourself up.
    if (grounded) launchY = feetY;
    ledgeRest = Math.max(0, ledgeRest - dt);
    if (pressed.has('Space') && !prone && !pushMul && !ledgeRest && tryLedge(running)) { ledgeStep(0); return; }
    if (vel.lengthSq() > 1e-6) {
      // Move along X and Z separately so you slide along walls instead of sticking.
      const reach = grounded ? PLAYER.stepHeight : PLAYER.mantle; // mid-jump you can grab an edge and climb up
      if (!tryMove(camera.position, vel.x * dt, 0, colliders, feetY, eye, reach)) vel.x = 0;
      if (!tryMove(camera.position, 0, vel.y * dt, colliders, feetY, eye, reach)) vel.y = 0;
      if (slide && vel.lengthSq() < 1e-6) endSlide(); // hit a wall: the slide just stops
      bobTime += dt * (prone ? 4 : crouch ? 6 : running ? 12 : 9) * Math.min(1, vel.length() / PLAYER.walkSpeed + 0.3);
    }

    // Up and down: jumping, falling off a crate, stepping up onto something low.
    const base = terrainFn?.(camera.position.x, camera.position.z) ?? 0;   // the sloping ground (the ditch), under any crates
    const ground = groundUnder(camera.position.x, camera.position.z, feetY, colliders, grounded ? PLAYER.stepHeight : PLAYER.mantle, base);
    // Walking down a slope you stay on it (no little falls); stepping off a crate still drops.
    const onSlope = grounded && ground === base && base !== 0 && feetY - ground < 0.25;
    if (!onSlope && (!grounded || feetY > ground + 0.001)) {
      if (grounded) peakY = feetY; // just left the ground
      vy -= PLAYER.gravity * dt;
      feetY += vy * dt;
      // Bump your head on a low ceiling instead of jumping through it.
      const level = storey ? Math.floor((Math.max(0, peakY) + 0.3) / storey) * storey : 0; // the floor you jumped from
      const top = level + ceiling - eye - PLAYER.headroom;
      if (feetY > top) { feetY = top; vy = Math.min(vy, 0); }
      peakY = Math.max(peakY, feetY);
      if (feetY <= ground) {
        const drop = peakY - ground;
        if (vy < -3) reportLanding(drop); // a real drop, not a little step
        // A big fall hurts your leg (the raid decides what that means, raidLocation.js).
        if (drop >= FALL.hurtFrom) window.dispatchEvent(new CustomEvent('raid:fall', { detail: { height: drop } }));
        if (drop >= PLAYER.landDipMinFall) landDip = Math.min(PLAYER.landDip, PLAYER.landDip * drop / 1.5);
        feetY = ground; vy = 0; grounded = true;
      } else grounded = false;
    } else {
      feetY = ground; // walked up onto something low
    }

    // Crouching eases you down and back up; a gentle head bob while walking.
    eye += ((slide ? PLAYER.slideEyeHeight : prone ? PLAYER.proneEyeHeight : crouch ? PLAYER.crouchEyeHeight : PLAYER.eyeHeight) - eye) * Math.min(1, dt * PLAYER.crouchEase * (slide ? 2.5 : 1)); // drop fast into a slide
    // A hurt leg: the bob dips harder on every other step (a limp).
    const limp = injuries > 0 ? Math.max(0, Math.sin(bobTime / 2)) * 0.05 * Math.min(2, injuries) : 0;
    const targetBob = moving && grounded ? Math.sin(bobTime) * PLAYER.bobAmount * (prone ? 0.3 : crouch ? 0.5 : 1) - limp : 0;
    bob += (targetBob - bob) * Math.min(1, dt * 12);
    // Wading: a slow heavy sway of the eyes, and a tint when they dip under the surface.
    const sway = wet > 0 && moving && grounded ? Math.sin(bobTime * WATER.bobSlow) * WATER.bobAmount * wet : 0;
    landDip -= landDip * Math.min(1, dt * PLAYER.landDipRecover);
    camera.position.y = feetY + eye + bob + sway - landDip;
    // Sprint: the view widens a touch, and eases back when you stop.
    if (!baseFov) baseFov = camera.fov;
    const wantFov = baseFov + (running && moving ? PLAYER.sprintFovBoost : 0);
    if (Math.abs(wantFov - camera.fov) > 0.01) { camera.fov += (wantFov - camera.fov) * Math.min(1, dt * PLAYER.fovEase); camera.updateProjectionMatrix(); }
    else if (camera.fov !== wantFov) { camera.fov = wantFov; camera.updateProjectionMatrix(); }
    if (wade > 0 || WATER_NOW.depth > 0) waterTint.set(WATER_NOW.depth > 0 ? WATER_NOW.surface - camera.position.y : 0);
    else waterTint.set(0);
    // Leaning: hold Q / E to put your head out to the side; add W to push it forward. Not while running or prone.
    const canLean = leaning && !running;
    const bothQE = pressed.has('KeyQ') && pressed.has('KeyE'); // Q + E together: straight forward
    const wantSide = !canLean || bothQE ? 0 : ((pressed.has('KeyE') || isDown('right')) ? 1 : 0) - ((pressed.has('KeyQ') || isDown('left')) ? 1 : 0);
    const wantFwd = canLean && (isDown('forward') || bothQE) ? 1 : 0;
    const ke = Math.min(1, dt * PLAYER.leanEase);
    lean += (wantSide - lean) * ke;
    leanFwd += (wantFwd - leanFwd) * ke;
    const leanLen = Math.hypot(lean, leanFwd);
    const norm = leanLen > 1 ? 1 / leanLen : 1; // a diagonal lean is no longer than a straight one
    leanOff.copy(side).multiplyScalar(lean * norm * PLAYER.leanDistance).addScaledVector(forward, leanFwd * norm * PLAYER.leanDistance);
    // Crouched and leaning forward, the head rises to look over a crate (never above standing eye height).
    leanOff.y = crouch ? leanFwd * norm * Math.max(0, Math.min(PLAYER.leanUp, PLAYER.eyeHeight - eye)) : 0;
    // Never into a wall: pull your head back until it's in open air.
    for (let i = 0; i < 4 && headBlocked(camera.position.x + leanOff.x, camera.position.z + leanOff.z, camera.position.y + leanOff.y, colliders); i++) leanOff.multiplyScalar(0.5);
    camera.position.add(leanOff);
    setRoll(roll - lean * norm * PLAYER.leanRollDeg * Math.PI / 180); // slide tilt + lean tilt
    const panting = stamina < PLAYER.pantBelow ? 1 - stamina / PLAYER.pantBelow : 0;
    // Anything solid just over your head (a wagon's floor, a table): you're in its shadow.
    const headTop = feetY + eye;
    under = colliders.some((b) => b.min.y >= headTop - 0.05 && b.min.y < headTop + PLAYER.coverAbove &&
      camera.position.x > b.min.x && camera.position.x < b.max.x && camera.position.z > b.min.z && camera.position.z < b.max.z);
    reportMovement({ moving, running, crouch, prone, under, slide: !!slide, high: outdoors && feetY > PLAYER.skylineFrom, slow, dt, panting, load, x: camera.position.x, z: camera.position.z, cartLoad: pushMul && cartLoadFn ? cartLoadFn() : -1 });
    staminaBar.set(stamina, winded);
  }

  function endSlide() {
    const release = slide.release;
    slide = null;
    crouch = true;
    if (!roomFor(PLAYER.crouchEyeHeight)) { prone = true; crouch = false; } // still under a wagon: lie down instead of getting stuck
    else if (release && roomFor(PLAYER.eyeHeight)) crouch = false;          // crouch-hold: C was let go during the slide
  }

  // On a ladder: W up, S down, nothing else. Off the top you step onto the roof; off the bottom, the ground.
  function climbStep(dt) {
    const dir = (isDown('forward') ? 1 : 0) - (isDown('back') ? 1 : 0);
    feetY += dir * PLAYER.climbSpeed * (1 - 0.3 * load) * dt; // a heavy bag makes it harder
    camera.position.x = climb.base.x;
    camera.position.z = climb.base.z;
    if (dir > 0 && feetY >= climb.top && !climb.exit) { // a pole: no roof up there, you just hang on at the top
      feetY = climb.top;
    } else if (dir > 0 && feetY >= climb.top) { // up and over the edge
      feetY = climb.top;
      camera.position.x = climb.exit.x;
      camera.position.z = climb.exit.z;
      climb = null;
    } else if (dir < 0 && feetY <= 0) { // down at the bottom: step off
      feetY = 0;
      climb = null;
    }
    feetY = Math.max(0, Math.min(feetY, climb?.top ?? feetY));
    vy = 0; grounded = true; peakY = feetY;
    eye += (PLAYER.eyeHeight - eye) * Math.min(1, dt * PLAYER.crouchEase);
    if (dir) bobTime += dt * 6;
    camera.position.y = feetY + eye;
    lastMove = { moving: dir !== 0, running: false };
    reportMovement({ moving: dir !== 0, running: false, crouch: false, ladder: true, high: outdoors && feetY > PLAYER.skylineFrom, dt, load, x: camera.position.x, z: camera.position.z });
    staminaBar.set(stamina, winded);
  }

  // Over a window sill or a low fence (src/raid/vaults.js): an arc from here to `to`, ducking under the lintel.
  function startVault(to, height) {
    if (climb || vault || ledge || !grounded || isBlocked(to.x, to.z, colliders, feetY, PLAYER.eyeHeight)) return false; // no room on the other side
    vault = { from: camera.position.clone(), to: to.clone(), h: height, feet0: feetY, t: 0 };
    crouch = false; prone = false; slide = null; lean = 0; leanFwd = 0; leanOff.set(0, 0, 0); roll = 0; setRoll(0); vel.set(0, 0);
    return true;
  }
  function vaultStep(dt) {
    vault.t = Math.min(1, vault.t + dt / PLAYER.vaultTime);
    const t = vault.t, s = t * t * (3 - 2 * t), arc = Math.sin(Math.PI * t);
    camera.position.x = THREE.MathUtils.lerp(vault.from.x, vault.to.x, s);
    camera.position.z = THREE.MathUtils.lerp(vault.from.z, vault.to.z, s);
    feetY = vault.feet0 + arc * Math.max(0.3, vault.h - vault.feet0 + 0.15); // over the sill and back to your own floor level
    eye = PLAYER.eyeHeight - arc * (PLAYER.eyeHeight - 0.8); // duck through the window
    camera.position.y = feetY + eye;
    lastMove = { moving: true, running: false };
    reportMovement({ moving: true, running: false, crouch: false, vault: true, dt, load, x: camera.position.x, z: camera.position.z });
    if (t >= 1) {
      // Back at the height you started; if there's nothing under you (a window upstairs), you fall.
      feetY = vault.feet0; vy = 0; peakY = feetY; eye = PLAYER.eyeHeight;
      grounded = groundUnder(camera.position.x, camera.position.z, feetY, colliders) >= feetY - 0.05;
      if (grounded) reportLanding(0.6); // the thump on the other side
      vault = null;
    }
  }

  // Ledges (#260). Look for an edge right in front of you that you can pull yourself up onto:
  // no higher than ledgeReach above where you jumped from, deep enough to stand on (not a window sill:
  // those are vaults), with nothing in the way on the way up and room on top for at least a crouch.
  function findLedge() {
    const { x, z } = camera.position;
    camera.getWorldDirection(forward);
    const dx = forward.x, dz = forward.z, len = Math.hypot(dx, dz);
    if (len < 0.3) return null; // looking straight up or down: no edge to aim at
    const ux = dx / len, uz = dz / len;
    const r = PLAYER.radius;
    const maxTop = launchY + PLAYER.ledgeReach * (1 - PLAYER.ledgeReachLoad * load);
    const ropeTop = ropeReachM() ? launchY + ropeReachM() : -Infinity; // with the rope ladder the 'noClimb' ledge is grabbable too
    const minTop = feetY + 0.3; // lower than this you just walk or step up
    // The top surface at a point: the highest box there that you could grab (tall walls are skipped here
    // and caught by the room checks below).
    const topAt = (px, pz) => {
      let top = -Infinity;
      for (const b of colliders) {
        if (b.max.y > (b.noClimb ? ropeTop : maxTop) || b.max.y < minTop || b.max.y <= top) continue;
        if (px > b.min.x && px < b.max.x && pz > b.min.z && pz < b.max.z) top = b.max.y;
      }
      return top;
    };
    // The edge: the first point ahead of your body that has a grabbable top.
    let d0 = -1, top = -Infinity;
    for (let d = r + 0.02; d <= r + 0.5; d += 0.06) {
      top = topAt(x + ux * d, z + uz * d);
      if (top > -Infinity) { d0 = d; break; }
    }
    if (d0 < 0) return null;
    // Where you end up: your whole body past the edge, standing on that same top.
    const td = d0 + r + 0.08, tx = x + ux * td, tz = z + uz * td;
    if (groundUnder(tx, tz, top, colliders, 0.02) < top - 0.02) return null;                  // too narrow (a sill, a fence)
    if (topAt(x + ux * (d0 + 0.45), z + uz * (d0 + 0.45)) < top - 0.02) return null;        // ...or it drops away right behind the edge
    // A ceiling above (the room's, set per place): the floor of the storey you'd be on, plus its height.
    const level = storey ? Math.floor((top + 0.3) / storey) * storey : 0;
    const headTop = level + ceiling - PLAYER.headroom;
    const fits = (eyeH) => top + eyeH <= headTop && !isBlocked(tx, tz, colliders, top, eyeH);
    if (!fits(PLAYER.crouchEyeHeight)) return null;                                          // no room for your head up there
    // Nothing overhead on the way up (a wagon's overhang, a beam) and nothing between you and the spot.
    if (isBlocked(x, z, colliders, feetY, top - feetY + PLAYER.crouchEyeHeight, PLAYER.stepHeight, r - 0.05)) return null;
    for (const s of [0.35, 0.7]) if (isBlocked(x + ux * td * s, z + uz * td * s, colliders, top, PLAYER.crouchEyeHeight, PLAYER.stepHeight, r - 0.05)) return null;
    return { to: new THREE.Vector3(tx, 0, tz), top, stand: fits(PLAYER.eyeHeight) };
  }
  function tryLedge(running = false) {
    if (climb || vault || ledge || hidden || prone) return false;
    const found = findLedge();
    if (!found) return false;
    const rise = found.top - feetY;
    ledge = {
      from: camera.position.clone(), to: found.to, feet0: feetY, top: found.top, eye0: eye, stand: found.stand, t: 0,
      time: (PLAYER.ledgeTime + PLAYER.ledgeTimePerM * Math.max(0, rise)) * (1 + PLAYER.ledgeTimeLoad * load),
      noise: running || vel.length() > PLAYER.walkSpeed + 0.5 ? NOISE.ledgeFast : NOISE.ledge,
    };
    vy = 0; slide = null; lean = 0; leanFwd = 0; leanOff.set(0, 0, 0); roll = 0; setRoll(0); vel.set(0, 0);
    return true;
  }
  // Two parts: first you haul yourself up the face (hands on the edge, head just over it),
  // then you swing your legs over and stand up on top (or stay crouched under a low ceiling).
  function ledgeStep(dt) {
    ledge.t = Math.min(1, ledge.t + dt / ledge.time);
    const t = ledge.t, ease = (k) => k * k * (3 - 2 * k);
    const hang = Math.min(PLAYER.crouchEyeHeight - 0.15, ledge.eye0); // eyes just over the edge while you pull up
    const endEye = ledge.stand ? PLAYER.eyeHeight : PLAYER.crouchEyeHeight;
    if (t < 0.6) {
      const k = ease(t / 0.6);
      feetY = THREE.MathUtils.lerp(ledge.feet0, ledge.top, k);
      eye = THREE.MathUtils.lerp(ledge.eye0, hang, k);
      // Lean in a little towards the wall as you go up.
      const inward = 0.08 * Math.sin(Math.PI * k);
      camera.position.x = ledge.from.x + (ledge.to.x - ledge.from.x) * inward;
      camera.position.z = ledge.from.z + (ledge.to.z - ledge.from.z) * inward;
    } else {
      const k = ease((t - 0.6) / 0.4);
      feetY = ledge.top;
      eye = THREE.MathUtils.lerp(hang, endEye, k);
      camera.position.x = THREE.MathUtils.lerp(ledge.from.x, ledge.to.x, k);
      camera.position.z = THREE.MathUtils.lerp(ledge.from.z, ledge.to.z, k);
    }
    camera.position.y = feetY + eye;
    lastMove = { moving: true, running: false };
    reportMovement({ moving: true, running: false, crouch: false, ledge: ledge.noise, dt, load, x: camera.position.x, z: camera.position.z });
    staminaBar.set(stamina, winded);
    if (t >= 1) {
      feetY = ledge.top; vy = 0; peakY = feetY; launchY = feetY; grounded = true;
      crouch = !ledge.stand; eye = endEye;
      ledge = null; ledgeRest = 0.25;
    }
  }

  // What the hands in view need (#264): the ledge being gripped, a wall beside a side lean.
  function handsPose() {
    const out = { ledgeT: -1, ledgeEdge: null, leanWall: 0 };
    if (ledge) {
      const dx = ledge.to.x - ledge.from.x, dz = ledge.to.z - ledge.from.z, len = Math.hypot(dx, dz) || 1, back = PLAYER.radius + 0.08;
      out.ledgeT = ledge.t;
      out.ledgeEdge = { x: ledge.to.x - dx / len * back, y: ledge.top, z: ledge.to.z - dz / len * back };
      return out;
    }
    const cx = camera.position.x, cz = camera.position.z;
    if (Math.abs(lean) > HANDS.leanThreshold) {
      const dir = Math.sign(lean), px = cx + side.x * dir * HANDS.wallReach, pz = cz + side.z * dir * HANDS.wallReach;
      if (isBlocked(px, pz, colliders, feetY, eye, 0.5, 0.05)) out.leanWall = dir;
    }
    return out;
  }

  // Inside a wardrobe / locker / wagon (src/raid/hiding.js): you stand still and look out.
  function hideIn(spot, onLeave) {
    if (climb || vault || ledge || hidden || !grounded) return false;
    hidden = { spot, onLeave };
    crouch = false; prone = false; slide = null; lean = 0; leanFwd = 0; leanOff.set(0, 0, 0); roll = 0; setRoll(0); vel.set(0, 0);
    return true;
  }
  function leaveHide() {
    if (!hidden) return;
    const { spot, onLeave } = hidden;
    hidden = null;
    feetY = spot.out.y; vy = 0; grounded = true; eye = PLAYER.eyeHeight;
    camera.position.set(spot.out.x, feetY + eye, spot.out.z);
    window.dispatchEvent(new CustomEvent('raid:noise', { detail: { kind: 'hide' } })); // the door scrapes as you step out
    onLeave?.();
  }
  function hideStep(dt) {
    // Any walking key and you step out.
    if (['forward', 'back', 'left', 'right'].some(isDown)) { leaveHide(); return; }
    camera.position.copy(hidden.spot.inside);
    feetY = hidden.spot.out.y; eye = hidden.spot.inside.y - feetY;
    lastMove = { moving: false, running: false };
    stamina = Math.min(1, stamina + dt / PLAYER.refillStill);
    const panting = stamina < PLAYER.pantBelow ? 1 - stamina / PLAYER.pantBelow : 0;
    reportMovement({ moving: false, running: false, crouch: false, hiding: true, dt, panting, load, x: camera.position.x, z: camera.position.z });
    staminaBar.set(stamina, winded);
  }

  // Grab a ladder (src/raid/ladders.js): from the ground you start at the bottom, from the roof at the top.
  function startClimb(ladder) {
    if (climb || ledge) return;
    // A pole has no fixed rungs: you take hold on the side you are standing (depotCatenary.js).
    climb = ladder.baseFor ? { ...ladder, base: ladder.baseFor(camera.position.x, camera.position.z) } : ladder;
    crouch = false; prone = false; slide = null; lean = 0; leanFwd = 0; leanOff.set(0, 0, 0); roll = 0; setRoll(0); vel.set(0, 0);
    if (feetY > ladder.top / 2) feetY = ladder.top - 0.05; // over the edge and onto the rungs
  }

  // A new place: back on the floor, standing up.
  function resetVertical() {
    feetY = 0; vy = 0; wade = 0; waterTint.set(0); grounded = true; crouch = false; prone = false; eye = PLAYER.eyeHeight;
    vel.set(0, 0); lean = 0; leanFwd = 0; leanOff.set(0, 0, 0); roll = 0; setRoll(0); climb = null; vault = null; slide = null; ledge = null; launchY = 0;
    landDip = 0; if (baseFov && camera.fov !== baseFov) { camera.fov = baseFov; camera.updateProjectionMatrix(); } // the camera is shared with the cellar and other screens
    if (hidden) { const h = hidden; hidden = null; h.onLeave?.(); }
  }

  // True while the player is in the game (not on the pause screen).
  // frozen: the cuffing scene (src/raid/cuffScene.js) owns the camera, and for the rest of the game you are not playing.
  let frozen = false;
  const isActive = () => (controls.isLocked || dragMode) && !isPanelOpen() && !frozen;

  return {
    update,
    controls,
    isActive,
    setFrozen(v) { frozen = !!v; vel.set(0, 0); },
    resetVertical,
    setCeiling: (h, s = 0) => { ceiling = h ?? Infinity; storey = s || 0; },
    setPushing: (on, mul = 1, loadFn = null) => { pushMul = on ? mul : 0; cartLoadFn = on ? loadFn : null; },
    setLoad: (share) => { load = Math.max(0, Math.min(1, share || 0)); },
    setInjuries: (n) => { injuries = n; },
    stamina: () => stamina,
    isCrouching: () => crouch,
    isProne: () => prone,
    startClimb,
    startVault,
    addSpaceAction: (fn) => { spaceActions.push(fn); },
    hideIn,
    leaveHide,
    isHiding: () => !!hidden,
    setPeeking(v) { peeking = !!v; if (peeking) { vel.set(0, 0); lastMove = { moving: false, running: false }; } },
    isPeeking: () => peeking,
    isVaulting: () => !!vault || !!ledge, // a ledge climb counts: no doors or pickups halfway up a wall
    isClimbing: () => !!climb,
    setOutdoors: (v) => { outdoors = !!v; },
    setTerrain: (fn) => { terrainFn = fn ?? null; },
    // Where your body is and what it's doing (src/raid/playerBody.js draws it).
    pose: () => ({ feetY, eye, crouch, prone, climbing: !!climb, vaulting: !!vault || !!ledge, hiding: !!hidden, grounded, vy, moving: lastMove.moving, running: lastMove.running, walk: bobTime, lean, leanFwd, leanY: leanOff.y, leanX: leanOff.x, leanZ: leanOff.z, ...handsPose() }),
    // A shove (baton blow): moves like walking would, in small steps, sliding along walls, so you
    // are never pushed into one; if you end up inside something anyway, you are nudged out.
    knock(dx, dz) {
      const n = Math.max(1, Math.ceil(Math.hypot(dx, dz) / 0.1));
      for (let i = 0; i < n; i++) {
        const sx = dx / n, sz = dz / n;
        if (!tryMove(camera.position, sx, 0, colliders, feetY, eye, PLAYER.stepHeight)) { /* slide */ }
        if (!tryMove(camera.position, 0, sz, colliders, feetY, eye, PLAYER.stepHeight)) { /* slide */ }
      }
      if (isBlocked(camera.position.x, camera.position.z, colliders, feetY, eye)) {
        const { x, z } = camera.position;
        for (let ring = 1; ring <= 20; ring++) {                   // nearest free spot, 5 cm rings out
          for (let a = 0; a < 16; a++) {
            const px = x + Math.cos((a / 16) * Math.PI * 2) * ring * 0.05, pz = z + Math.sin((a / 16) * Math.PI * 2) * ring * 0.05;
            if (!isBlocked(px, pz, colliders, feetY, eye)) { camera.position.x = px; camera.position.z = pz; return; }
          }
        }
      }
    },
    isMoving: () => isActive() && lastMove.moving,
    isRunning: () => isActive() && lastMove.running,
  };
}

// Something blocks you if it's in your way between your knees and your eyes:
// lower than a step you walk up onto, higher than your eyes you pass under (door lintels).
function isBlocked(x, z, colliders, feetY, eye, reach = PLAYER.stepHeight, r = PLAYER.radius) {
  return colliders.some(
    (box) =>
      box.min.y < feetY + eye && box.max.y > feetY + reach &&
      x + r > box.min.x && x - r < box.max.x && z + r > box.min.z && z - r < box.max.z
  );
}

// Is this spot at head height inside something? (a small radius: your head, not your body)
function headBlocked(x, z, y, colliders) {
  const r = 0.12;
  return colliders.some((b) => y > b.min.y && y < b.max.y && x + r > b.min.x && x - r < b.max.x && z + r > b.min.z && z - r < b.max.z);
}

// The highest top you could be standing on here (0 = the floor).
function groundUnder(x, z, feetY, colliders, reach = PLAYER.stepHeight, base = 0) {
  const r = PLAYER.radius * 0.6; // most of your feet must be on it
  let ground = base;
  for (const box of colliders) {
    if (box.max.y > feetY + reach || box.max.y <= ground) continue;
    if (x + r > box.min.x && x - r < box.max.x && z + r > box.min.z && z - r < box.max.z) ground = box.max.y;
  }
  return ground;
}

// Returns false if the way was blocked.
function tryMove(position, dx, dz, colliders, feetY, eye, reach) {
  if (isBlocked(position.x + dx, position.z + dz, colliders, feetY, eye, reach)) return false;
  position.x += dx;
  position.z += dz;
  return true;
}

// The stamina bar: a thin bar above the light gem, only while it isn't full.
function createStaminaBar() {
  const el = document.createElement('div');
  el.style.cssText = `position:fixed;left:50%;bottom:62px;transform:translateX(-50%);width:120px;height:5px;z-index:10;
    pointer-events:none;background:rgba(0,0,0,.5);border:1px solid #5a4632;display:none`;
  const fill = document.createElement('div');
  fill.style.cssText = 'height:100%;width:100%;background:#9fbf6a';
  el.appendChild(fill);
  document.body.appendChild(el);
  return {
    set(stamina, winded) {
      el.style.display = stamina < 0.999 ? 'block' : 'none';
      fill.style.width = `${stamina * 100}%`;
      fill.style.background = winded ? '#d9583b' : stamina < PLAYER.pantBelow ? '#e0a03a' : '#9fbf6a';
    },
  };
}

function createCrosshair() {
  const el = document.createElement('div');
  el.style.cssText = `
    position: fixed; left: 50%; top: 50%; width: 4px; height: 4px; margin: -2px 0 0 -2px;
    border-radius: 50%; background: rgba(230, 225, 210, 0.8); pointer-events: none; display: none;`;
  document.body.appendChild(el);
  return el;
}
