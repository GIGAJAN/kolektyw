// Brick textures drawn in code (no image files), plus a seeded random
// so every player gets exactly the same rubble and brick colours.
import * as THREE from 'three';

export function seededRandom(seed) {
  return () => {
    seed = (seed + 0x6d2b79f5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// One texture tile covers this many metres (4 bricks wide, 8 rows tall).
const BRICK_TILE = { width: 1.0, height: 0.6 };

export function makeBrickTexture({ colors, mortar, grime = 0, seed = 1 }) {
  const rand = seededRandom(seed);
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 256;
  const g = canvas.getContext('2d');

  g.fillStyle = mortar;
  g.fillRect(0, 0, 256, 256);

  const bw = 64, bh = 32, gap = 5;
  for (let row = 0; row < 8; row++) {
    const offset = row % 2 ? bw / 2 : 0; // staggered rows like a real wall
    for (let col = -1; col < 5; col++) {
      g.fillStyle = colors[Math.floor(rand() * colors.length)];
      g.fillRect(col * bw + offset + gap / 2, row * bh + gap / 2, bw - gap, bh - gap);
    }
  }

  // Dirt and damp patches so the wall doesn't look brand new.
  for (let i = 0; i < grime; i++) {
    g.fillStyle = `rgba(45, 50, 35, ${0.04 + rand() * 0.1})`;
    g.fillRect(rand() * 256, rand() * 256, 6 + rand() * 40, 6 + rand() * 60);
  }

  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.wrapS = texture.wrapT = THREE.RepeatWrapping;
  texture.anisotropy = 4;
  return texture;
}

// Material whose bricks stay the same size whatever the surface size is.
// Pass (1, 1) for shapes whose texture coordinates are already in metres.
export function brickMaterial(texture, width, height) {
  const map = texture.clone();
  map.repeat.set(width / BRICK_TILE.width, height / BRICK_TILE.height);
  map.needsUpdate = true;
  return new THREE.MeshStandardMaterial({ map, roughness: 0.95 });
}
