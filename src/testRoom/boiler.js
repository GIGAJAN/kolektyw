// An old brick boiler: concrete plinth, round firebox opening with ash inside,
// a half-round notch on top, rusty iron straps and a hatch.
import * as THREE from 'three';
import { makeBrickTexture, brickMaterial } from './textures.js';

const B = {
  width: 4.4, depth: 3.4, height: 3.4, // brick body
  plinth: 0.45,                        // concrete base under it
  front: 1.4,                          // thickness of the front wall = depth of the firebox
  holeX: -0.5, holeY: 1.2, holeRadius: 0.75,
  topWidth: 2.8, topHeight: 1.1, notchRadius: 0.95,
};

export function createBoiler() {
  const boiler = new THREE.Group();
  const bricks = makeBrickTexture({
    colors: ['#c9a27a', '#d4b48c', '#b9865e', '#cfa983', '#a87b58', '#d9c2a0', '#bf9470', '#9c9a6e'],
    mortar: '#8f8a7c', grime: 40, seed: 7,
  });
  const worldBricks = brickMaterial(bricks, 1, 1);
  const rust = new THREE.MeshStandardMaterial({ color: 0x5a3a26, roughness: 0.8, metalness: 0.4 });
  const mossyConcrete = new THREE.MeshStandardMaterial({ color: 0x8a9174, roughness: 1 });
  const soot = new THREE.MeshStandardMaterial({ color: 0x15130f, roughness: 1, side: THREE.BackSide });
  const ash = new THREE.MeshStandardMaterial({ color: 0x8c8880, roughness: 1 });
  const archBricks = new THREE.MeshStandardMaterial({ color: 0xd6b48e, roughness: 0.95 });

  const { width: w, depth: d, height: h, plinth: p } = B;
  const frontZ = d / 2; // front face of the boiler

  const plinth = new THREE.Mesh(new THREE.BoxGeometry(w + 0.5, p, d + 0.5), mossyConcrete);
  plinth.position.y = p / 2;
  boiler.add(plinth);

  // Back part of the body: a plain brick block.
  const bodyDepth = d - B.front;
  const body = new THREE.Mesh(new THREE.BoxGeometry(w, h, bodyDepth), brickMaterial(bricks, w, h));
  body.position.set(0, p + h / 2, -B.front / 2);
  boiler.add(body);

  // Front wall with a real round hole cut through it.
  const frontShape = new THREE.Shape();
  frontShape.moveTo(-w / 2, 0);
  frontShape.lineTo(w / 2, 0);
  frontShape.lineTo(w / 2, h);
  frontShape.lineTo(-w / 2, h);
  frontShape.lineTo(-w / 2, 0);
  const hole = new THREE.Path();
  hole.absarc(B.holeX, B.holeY, B.holeRadius, 0, Math.PI * 2, false);
  frontShape.holes.push(hole);
  const front = new THREE.Mesh(
    new THREE.ExtrudeGeometry(frontShape, { depth: B.front, bevelEnabled: false, curveSegments: 32 }),
    worldBricks
  );
  front.position.set(0, p, frontZ - B.front);
  boiler.add(front);

  // Inside of the firebox: sooty tunnel, back wall and a heap of ash.
  const tunnel = new THREE.Mesh(
    new THREE.CylinderGeometry(B.holeRadius * 0.99, B.holeRadius * 0.99, B.front, 32, 1, true),
    soot
  );
  tunnel.rotation.x = Math.PI / 2;
  tunnel.position.set(B.holeX, p + B.holeY, frontZ - B.front / 2);
  boiler.add(tunnel);
  const back = new THREE.Mesh(new THREE.CircleGeometry(B.holeRadius, 32), soot.clone());
  back.material.side = THREE.FrontSide;
  back.position.set(B.holeX, p + B.holeY, frontZ - B.front + 0.01);
  boiler.add(back);
  const ashPile = new THREE.Mesh(new THREE.SphereGeometry(0.6, 16, 8, 0, Math.PI * 2, 0, Math.PI / 2), ash);
  ashPile.scale.set(1, 0.45, 1.6);
  ashPile.position.set(B.holeX, p + B.holeY - B.holeRadius + 0.02, frontZ - B.front / 2);
  boiler.add(ashPile);

  // Ring of lighter bricks framing the opening.
  const ring = new THREE.Mesh(new THREE.TorusGeometry(B.holeRadius + 0.09, 0.1, 8, 40), archBricks);
  ring.scale.z = 0.4;
  ring.position.set(B.holeX, p + B.holeY, frontZ + 0.01);
  boiler.add(ring);

  // Top section with a half-round notch cut out of it.
  const tw = B.topWidth, th = B.topHeight, r = B.notchRadius;
  const topShape = new THREE.Shape();
  topShape.moveTo(-tw / 2, 0);
  topShape.lineTo(tw / 2, 0);
  topShape.lineTo(tw / 2, th);
  topShape.lineTo(r, th);
  topShape.absarc(0, th, r, 0, Math.PI, true); // dips down through the middle
  topShape.lineTo(-tw / 2, th);
  topShape.lineTo(-tw / 2, 0);
  const topDepth = 0.6;
  const top = new THREE.Mesh(
    new THREE.ExtrudeGeometry(topShape, { depth: topDepth, bevelEnabled: false, curveSegments: 24 }),
    worldBricks
  );
  const topZ = frontZ - topDepth - 0.4;
  top.position.set(B.holeX, p + h, topZ);
  boiler.add(top);
  const notchRim = new THREE.Mesh(new THREE.TorusGeometry(r + 0.08, 0.09, 8, 24, Math.PI), archBricks);
  notchRim.rotation.z = Math.PI; // the lower half of the ring
  notchRim.scale.z = 0.5;
  notchRim.position.set(B.holeX, p + h + th, topZ + topDepth + 0.01);
  boiler.add(notchRim);

  // Rusty iron straps on the corners and down the middle.
  const strapH = h + 0.15;
  for (const x of [-w / 2, w / 2, 0.9]) {
    const strap = new THREE.Mesh(new THREE.BoxGeometry(0.12, strapH, 0.12), rust);
    strap.position.set(x, p + strapH / 2, frontZ + 0.03);
    boiler.add(strap);
  }
  const band = new THREE.Mesh(new THREE.BoxGeometry(w + 0.1, 0.1, 0.1), rust);
  band.position.set(0, p + h, frontZ + 0.05);
  boiler.add(band);

  boiler.add(createHatch(rust, p + h - 0.2, frontZ));
  boiler.add(createRail(rust, w, frontZ + 0.55));
  return boiler;
}

// Square inspection hatch sticking up above the body, like in old boiler houses.
function createHatch(rust, centerY, frontZ) {
  const hatch = new THREE.Group();
  const w = 0.85, h = 1.5, bar = 0.08;
  const inside = new THREE.Mesh(
    new THREE.BoxGeometry(w, h, 0.3),
    new THREE.MeshStandardMaterial({ color: 0x241f19, roughness: 1 })
  );
  hatch.add(inside);
  for (const [sx, sy, x, y] of [
    [w + bar, bar, 0, h / 2], [w + bar, bar, 0, -h / 2], [bar, h, -w / 2, 0], [bar, h, w / 2, 0],
  ]) {
    const piece = new THREE.Mesh(new THREE.BoxGeometry(sx, sy, 0.34), rust);
    piece.position.set(x, y, 0);
    hatch.add(piece);
  }
  hatch.position.set(1.4, centerY, frontZ - 0.1);
  return hatch;
}

// Low iron rail lying in front of the boiler.
function createRail(rust, width, z) {
  const rail = new THREE.Group();
  const length = width + 0.8;
  const top = new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.03, length, 8), rust);
  top.rotation.z = Math.PI / 2;
  top.position.y = 0.32;
  rail.add(top);
  for (let x = -length / 2; x <= length / 2 + 0.01; x += 0.4) {
    const post = new THREE.Mesh(new THREE.CylinderGeometry(0.018, 0.018, 0.32, 6), rust);
    post.position.set(x, 0.16, 0);
    rail.add(post);
  }
  rail.position.z = z;
  rail.rotation.x = -0.25; // slightly bent over, nobody has fixed it in years
  return rail;
}
