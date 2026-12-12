// The barrel stove: a rusty 200-litre oil drum on a few bricks, with a hatch
// cut into the front where the fire glows, and a stovepipe up to the ceiling
// and out through the wall. This is the station where cable gets burnt (#10).
import * as THREE from 'three';
import { rustySteel, surfaceMaterial, glowTexture } from './textures.js';

const DRUM = { radius: 0.29, height: 0.88, lift: 0.08 }; // lift = height of the bricks under it
const HATCH = { width: 0.26, height: 0.2, y: 0.34 };     // y = middle of the hatch above the floor

// position: where it stands. facing: angle (radians) the hatch points to.
export function createBarrelStove({ position, facing = 0, pipeToWallAt }) {
  const stove = new THREE.Group();
  stove.position.copy(position);
  stove.rotation.y = facing;

  const steel = surfaceMaterial(rustySteel(), { bump: 0.6, metalness: 0.55 }); // same rusty steel as the fireplace hood
  const darkSteel = new THREE.MeshStandardMaterial({ color: 0x2b2725, roughness: 0.6, metalness: 0.6 });
  const brick = new THREE.MeshStandardMaterial({ color: 0x8a4a35, roughness: 1 });
  const add = (mesh, x, y, z) => {
    mesh.position.set(x, y, z);
    mesh.castShadow = mesh.receiveShadow = true;
    stove.add(mesh);
    return mesh;
  };

  // Bricks under the drum, so the floor doesn't get scorched.
  for (const [x, z, turn] of [[0.12, 0.1, 0], [-0.12, -0.1, 0], [0.1, -0.14, 1.4], [-0.1, 0.14, 1.4]]) {
    add(new THREE.Mesh(new THREE.BoxGeometry(0.24, DRUM.lift, 0.11), brick), x, DRUM.lift / 2, z).rotation.y = turn;
  }

  // The drum with its two rolling ridges, and a lid on top.
  const drumY = DRUM.lift + DRUM.height / 2;
  add(new THREE.Mesh(new THREE.CylinderGeometry(DRUM.radius, DRUM.radius, DRUM.height, 28), steel), 0, drumY, 0);
  for (const k of [-1, 1]) {
    const ridge = add(new THREE.Mesh(new THREE.TorusGeometry(DRUM.radius + 0.004, 0.012, 6, 28), steel), 0, drumY + k * DRUM.height / 6, 0);
    ridge.rotation.x = Math.PI / 2;
  }
  add(new THREE.Mesh(new THREE.CylinderGeometry(DRUM.radius + 0.01, DRUM.radius + 0.01, 0.02, 28), darkSteel), 0, DRUM.lift + DRUM.height + 0.01, 0);

  // The hatch: a glowing opening in the front, with its little door hanging open.
  const frontX = DRUM.radius - 0.01;
  // Darker than it looks: the cellar's bright exposure would wash a full orange out to white.
  const fireMat = new THREE.MeshBasicMaterial({ color: 0xb8360a });
  // The frame is deep enough to reach back into the curved drum, so its side edges don't float off it.
  const frameFront = DRUM.radius + 0.015, frameDepth = 0.07, frameW = HATCH.width + 0.04;
  add(new THREE.Mesh(new THREE.BoxGeometry(frameDepth, HATCH.height + 0.04, frameW), darkSteel), frameFront - frameDepth / 2, HATCH.y, 0);
  const opening = add(new THREE.Mesh(new THREE.PlaneGeometry(HATCH.width, HATCH.height), fireMat), frameFront + 0.002, HATCH.y, 0);
  opening.rotation.y = Math.PI / 2; // face out of the front of the drum
  opening.castShadow = false;
  // The door hangs from a hinge on the frame's side edge, swung open past square (its far edge points out and to the side).
  const open = { x: 0.6, z: 0.8 };                       // unit direction from the hinge to the door's free edge
  const hinge = { x: frameFront, z: frameW / 2 };
  const flap = add(new THREE.Mesh(new THREE.BoxGeometry(0.015, HATCH.height, HATCH.width), steel),
    hinge.x + open.x * HATCH.width / 2, HATCH.y, hinge.z + open.z * HATCH.width / 2);
  flap.rotation.y = Math.atan2(-open.x, -open.z); // turns the box's long (z) side onto the open direction

  // Soft glow in front of the hatch.
  const glow = new THREE.Sprite(new THREE.SpriteMaterial({
    map: glowTexture(1), color: 0xff5a14, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false,
  }));
  glow.scale.set(0.7, 0.55, 1);
  glow.position.set(frontX + 0.08, HATCH.y, 0);
  stove.add(glow);

  // Flickering orange light that lights up the floor and walls around it.
  // A little away from the hatch, so the open flap right next to it isn't blown out.
  const light = new THREE.PointLight(0xff8a3a, 6, 5, 1.8);
  light.position.set(frontX + 0.6, HATCH.y + 0.15, 0);
  stove.add(light);

  // Stovepipe: straight up from the lid, then sideways out through the wall.
  const pipeTop = 2.05;
  const pipeR = 0.06;
  const up = add(new THREE.Mesh(new THREE.CylinderGeometry(pipeR, pipeR, pipeTop - (DRUM.lift + DRUM.height), 12), darkSteel),
    0, (pipeTop + DRUM.lift + DRUM.height) / 2, 0);
  up.castShadow = true;
  add(new THREE.Mesh(new THREE.SphereGeometry(pipeR * 1.05, 12, 8), darkSteel), 0, pipeTop, 0); // elbow
  if (pipeToWallAt) {
    // pipeToWallAt: how far behind the stove (in its own direction) the wall is.
    const side = add(new THREE.Mesh(new THREE.CylinderGeometry(pipeR, pipeR, pipeToWallAt, 12), darkSteel), -pipeToWallAt / 2, pipeTop, 0);
    side.rotation.z = Math.PI / 2;
  }

  // Walls bump into this box.
  const solid = new THREE.Mesh(
    new THREE.BoxGeometry(DRUM.radius * 2 + 0.1, DRUM.lift + DRUM.height, DRUM.radius * 2 + 0.1),
    new THREE.MeshBasicMaterial({ visible: false })
  );
  solid.position.y = (DRUM.lift + DRUM.height) / 2;
  stove.add(solid);
  stove.userData.solids = [solid];

  let time = 0;
  let roar = 0; // 0 = quiet fire, 1 = roaring while cable burns (eases in and out)
  let burning = false;
  return {
    object: stove,
    // While cable burns, the fire roars: brighter, faster flicker, bigger glow.
    setBurning(on) { burning = on; },
    update(dt) {
      time += dt;
      roar += ((burning ? 1 : 0) - roar) * Math.min(1, dt * 4);
      const speed = 1 + roar * 0.8;
      // Several sine waves at odd speeds make the fire look restless, not regular.
      const f = 0.8 + 0.12 * Math.sin(time * 13.1 * speed) + 0.07 * Math.sin(time * 27.3 * speed + 0.7) + 0.05 * Math.sin(time * 4.3 + 2.1);
      light.intensity = 6 * f * (1 + roar * 1.6);
      glow.material.opacity = 0.45 + 0.15 * (f - 0.8) * 4 + roar * 0.3;
      glow.scale.set(0.7 + roar * 0.4, 0.55 + roar * 0.35, 1);
      fireMat.color.setRGB(0.62 + 0.15 * f + roar * 0.15, 0.16 + 0.06 * f + roar * 0.12, 0.03);
    },
  };
}
