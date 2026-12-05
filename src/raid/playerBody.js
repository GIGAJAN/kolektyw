// Your own body, as a real thing in the world: look down and you see your
// jacket, legs and boots; the right hand holds the flashlight where you look;
// knees bend when you crouch, legs swing when you walk, and in the cellar it
// casts a shadow. There's no head: your eyes (the camera) are where it would be.
// It also tells the stealth code where your head, chest and knees are, so a
// guard sees exactly which parts of you stick out from behind cover.
import * as THREE from 'three';
import { BODY, PLAYER, HANDS } from '../data/player.js';
import { setBodyPoints } from './stealth.js';
import { flashlightOn } from './flashlight.js';
import { hasHeadlamp } from './lightGear.js';
import { updateSneakVignette } from './sneakVignette.js';

// Places with no flashlight in hand (the elevator ride is part of the courtyard).
const HOME_PLACES = ['cellar', 'courtyard'];

const LEG = 0.45; // thigh and shin length

// Where the flashlight's glass is in the world (the beam starts there), or null with no body.
let lensAt = null;
export const flashlightLens = () => lensAt;

// camera, player (walking controls), views (views.js)
export function startPlayerBody({ camera, player, views }) {
  const body = buildBody();
  const euler = new THREE.Euler(0, 0, 0, 'YXZ');
  const fwd = new THREE.Vector3();
  const points = [new THREE.Vector3(), new THREE.Vector3(), new THREE.Vector3()];
  // Hands that reach (#264): w = how much (0..1, eased), x / z = the arm angles to ease towards.
  const hands = [{ w: 0, x: 0, z: 0 }, { w: 0, x: 0, z: 0 }]; // left, right
  let doorReach = 0; // seconds left of the left hand reaching for a door handle
  window.addEventListener('player:door', () => { doorReach = HANDS.doorReachSeconds; });

  views.onFrame((dt, place) => {
    const scene = place?.scene;
    if (!scene) { updateSneakVignette(false, dt); return; }
    const atHome = HOME_PLACES.includes(views.active);
    if (body.root.parent !== scene) scene.add(body.root);
    const pose = player.pose?.();
    if (!pose) { updateSneakVignette(false, dt); return; }
    // Someone else moves the camera (the elevator ride, a cutscene): no body then.
    const own = !pose.hiding && Math.abs(camera.position.y - (pose.feetY + pose.eye)) < 0.25; // hidden in a locker: no body
    body.root.visible = own;
    if (pose.hiding) { // in a locker: the guards can only check the spot your eyes are at (inside it)
      for (const p of points) p.copy(camera.position);
      setBodyPoints(points);
    }
    // Edges darken while you sneak; not in a locker, the elevator or a cutscene (cuffScene has its own).
    // Off behind the pause screen and other panels too (isActive is false there).
    updateSneakVignette(own && player.isActive() && (pose.crouch || pose.prone), dt);
    if (!own) { lensAt = null; return; }

    euler.setFromQuaternion(camera.quaternion);
    const yaw = euler.y, pitch = THREE.MathUtils.clamp(euler.x, -1.25, 0.9);
    const crouch = THREE.MathUtils.clamp((PLAYER.eyeHeight - pose.eye) / (PLAYER.eyeHeight - PLAYER.crouchEyeHeight), 0, 1); // 0 standing .. 1 crouched
    // 0 crouched .. 1 flat on the ground (V): the whole body tips forward from the feet.
    const lie = THREE.MathUtils.clamp((PLAYER.crouchEyeHeight - pose.eye) / (PLAYER.crouchEyeHeight - PLAYER.proneEyeHeight), 0, 1);

    // The body stands a little behind your eyes, so looking down you see your chest and legs, not inside them.
    fwd.set(-Math.sin(yaw), 0, -Math.cos(yaw));
    const back = THREE.MathUtils.lerp(BODY.behindEyes + BODY.behindWhenCrouched * crouch, BODY.proneLength, lie);
    // Leaning (hold Q / E) moves your head, not your feet: the body stays put and tilts towards it.
    body.root.position.set(camera.position.x - (pose.leanX ?? 0) - fwd.x * back, pose.feetY + BODY.proneLift * lie, camera.position.z - (pose.leanZ ?? 0) - fwd.z * back);
    body.root.rotation.set(-Math.PI / 2 * 0.96 * lie, yaw, 0); // lying: tipped forward, head where your eyes are

    // Hips drop as you crouch; knees bend to keep your feet on the ground.
    const hipH = THREE.MathUtils.lerp(THREE.MathUtils.lerp(BODY.hipStanding, BODY.hipCrouched, crouch), BODY.hipStanding, lie); // legs straight when lying
    let knee = Math.acos(Math.min(1, hipH / (2 * LEG)));
    if (!pose.grounded) knee += 0.35; // tuck your legs in a jump
    const swing = pose.moving && (pose.grounded || pose.climbing) ? Math.sin(pose.walk) * (pose.running ? 0.65 : 0.45) * (1 - 0.5 * crouch) * (1 - 0.6 * lie) : 0;
    body.hips.position.y = hipH;
    body.legs.forEach((leg, i) => {
      const s = i === 0 ? swing : -swing;
      leg.thigh.rotation.x = knee + s;
      leg.shin.rotation.x = -2 * knee - Math.max(0, -s) * 0.9;
    });
    body.torso.rotation.x = -0.25 * crouch * (1 - lie); // lean forward a little when sneaking
    body.torso.rotation.z = -0.3 * (pose.lean ?? 0); // tilt towards where your head leans
    // Left arm swings; the right one points the flashlight wherever you look.
    // Crawling, the arms reach forward along the ground (a quarter turn more, since the body lies flat).
    body.leftArm.rotation.x = -swing * 0.8 + lie * Math.PI * 0.7;
    // With the headlamp your right hand is free: it swings like the left one, no flashlight in it.
    // Torch off = put away (hidden, hand free); at home (cellar, courtyard) you carry none at all.
    const headlamp = hasHeadlamp();
    const torchOut = !headlamp && flashlightOn() && !atHome;
    body.torch.visible = body.lens.visible = torchOut;
    body.rightArm.rotation.x = !torchOut ? swing * 0.8 + lie * Math.PI * 0.7 : Math.PI / 2 + pitch + lie * Math.PI / 2;
    // On a ladder both hands go up onto the rungs, one after the other.
    if (pose.climbing) {
      const reach = Math.sin(pose.walk) * 0.35;
      body.leftArm.rotation.x = Math.PI * 0.85 + reach;
      body.rightArm.rotation.x = Math.PI * 0.85 - reach;
    }

    // Hands that reach for something: the edge you climb, a wall beside a lean, a door handle.
    // (Not low cover when leaning forward: the head is then ~0.9 m ahead of the shoulders, out of the arms' reach.)
    doorReach = Math.max(0, doorReach - dt);
    const shoulderY = pose.feetY + hipH + 0.56;
    // The arm angle that points the glove at a spot f metres ahead of the body, at world height y.
    const aim = (f, y) => Math.atan2(f, shoulderY - y);
    const [hl, hr] = hands;
    let wantL = false, wantR = false;
    if (pose.ledgeEdge) {
      // Both hands on the edge; as the edge drops below your shoulders the arms push down on their own.
      const e = pose.ledgeEdge;
      const f = (e.x - body.root.position.x) * fwd.x + (e.z - body.root.position.z) * fwd.z; // how far ahead of the body the edge is
      // The real edge is below the bottom of the screen while you haul (your eyes are just over it), so
      // during the haul the gloves are held up into view; on the push-over they sink to the real spot.
      const grip = aim(Math.max(0.1, f), e.y), push = THREE.MathUtils.clamp((pose.ledgeT - 0.6) / 0.4, 0, 1);
      hl.x = hr.x = THREE.MathUtils.lerp(Math.max(grip, HANDS.ledgeGripArm), grip, push);
      hl.z = hr.z = 0;
      wantL = wantR = pose.ledgeT < 0.93;
    } else if (doorReach > 0) {
      hl.x = HANDS.doorArmForward; hl.z = 0.1; // up into view (aiming at the real handle keeps it below the screen)
      wantL = true;
    } else if (pose.leanWall) {
      // Palm flat on the wall at chest height. The torch hand stays on the torch.
      const left = pose.leanWall < 0, h = left ? hl : hr;
      // The body stays put while the head leans 0.7 m out, so the arm can't reach the wall itself:
      // it reaches up and forward towards the corner instead, where you can see it.
      if (left || !torchOut) { h.x = HANDS.wallArmForward; h.z = pose.leanWall * HANDS.wallArmOut; if (left) wantL = true; else wantR = true; }
    }
    const k = Math.min(1, dt / HANDS.blendSeconds);
    for (const [i, arm] of [body.leftArm, body.rightArm].entries()) {
      const h = hands[i], want = i === 0 ? wantL : wantR;
      h.w += ((want ? 1 : 0) - h.w) * k;
      if (h.w < 0.002) { h.w = 0; arm.rotation.z = 0; continue; }
      arm.rotation.x += (h.x - arm.rotation.x) * h.w;
      arm.rotation.z = h.z * h.w;
    }

    // For the guards' eyes: head, chest and knees in the world.
    body.root.updateMatrixWorld(true);
    points[0].copy(camera.position);
    body.chest.getWorldPosition(points[1]);
    body.kneeMark.getWorldPosition(points[2]);
    setBodyPoints(points);
    lensAt = !torchOut ? null : body.lensTip.getWorldPosition(lensAt ?? new THREE.Vector3());
  });
}

function buildBody() {
  const mat = (c) => new THREE.MeshStandardMaterial({ color: c, roughness: 0.9 });
  const jacket = mat(0x4a4f3f), trousers = mat(0x2b2d27), boots = mat(0x14160f), gloves = mat(0x2b2d27);
  const box = (parent, w, h, d, m, x, y, z) => {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), m);
    mesh.position.set(x, y, z);
    mesh.castShadow = true;
    mesh.raycast = () => {}; // never in the way when you aim at a cable or a door
    parent.add(mesh);
    return mesh;
  };
  const root = new THREE.Group();
  root.rotation.order = 'YXZ'; // turn (yaw) first, then tip forward when lying down
  const hips = new THREE.Group(); // everything above the legs hangs from here
  root.add(hips);

  const legs = [-0.11, 0.11].map((x) => {
    const thigh = new THREE.Group();
    thigh.position.set(x, 0, 0);
    hips.add(thigh);
    box(thigh, 0.16, LEG, 0.18, trousers, 0, -LEG / 2, 0);
    const shin = new THREE.Group();
    shin.position.y = -LEG;
    thigh.add(shin);
    box(shin, 0.15, LEG, 0.16, trousers, 0, -LEG / 2, 0);
    box(shin, 0.17, 0.1, 0.3, boots, 0, -LEG - 0.02, -0.06); // boot, toes forward
    return { thigh, shin };
  });
  // A point between the knees, for the guards (stays put in the hips' frame).
  const kneeMark = new THREE.Object3D();
  kneeMark.position.set(0, -0.4, -0.1);
  hips.add(kneeMark);

  const torso = new THREE.Group();
  hips.add(torso);
  box(torso, 0.48, 0.62, 0.28, jacket, 0, 0.31, 0);
  box(torso, 0.3, 0.12, 0.26, jacket, 0, 0.66, 0.02); // collar
  const chest = new THREE.Object3D();
  chest.position.set(0, 0.38, 0);
  torso.add(chest);

  const leftArm = new THREE.Group();
  leftArm.position.set(-0.31, 0.56, 0);
  torso.add(leftArm);
  box(leftArm, 0.13, 0.58, 0.15, jacket, 0, -0.29, 0);
  box(leftArm, 0.12, 0.1, 0.13, gloves, 0, -0.62, 0);

  const rightArm = new THREE.Group();
  rightArm.position.set(0.29, 0.56, 0);
  torso.add(rightArm);
  box(rightArm, 0.13, 0.56, 0.15, jacket, 0, -0.28, 0);
  box(rightArm, 0.12, 0.1, 0.13, gloves, 0, -0.6, 0);
  // The flashlight in the glove, pointing along the arm (where you look).
  const torch = box(rightArm, 0.06, 0.22, 0.06, mat(0x2b2d27), 0, -0.72, -0.02);
  const lens = box(rightArm, 0.07, 0.01, 0.07, new THREE.MeshBasicMaterial({ color: 0xffe3a8 }), 0, -0.835, -0.02);
  lens.castShadow = false;
  const lensTip = new THREE.Object3D(); // just past the glass: the beam starts here, so it doesn't light your own arm
  lensTip.position.set(0, -0.88, -0.02);
  rightArm.add(lensTip);

  return { root, hips, legs, torso, chest, kneeMark, leftArm, rightArm, torch, lens, lensTip };
}
