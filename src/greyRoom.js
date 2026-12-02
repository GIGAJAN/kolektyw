// A plain grey test room (floor, ceiling, 4 walls) with a dim ceiling lamp.
// Placeholder for the project skeleton; real buildings come later.
import * as THREE from 'three';

const ROOM = { width: 12, depth: 12, height: 3.5, wallThickness: 0.2 };

export function createGreyRoom() {
  const room = new THREE.Group();
  const concrete = new THREE.MeshStandardMaterial({ color: 0x7a7a78, roughness: 0.95 });
  const floorMat = new THREE.MeshStandardMaterial({ color: 0x55534f, roughness: 1 });

  const { width: w, depth: d, height: h, wallThickness: t } = ROOM;

  const floor = new THREE.Mesh(new THREE.BoxGeometry(w, t, d), floorMat);
  floor.position.y = -t / 2;
  room.add(floor);

  const ceiling = new THREE.Mesh(new THREE.BoxGeometry(w, t, d), concrete);
  ceiling.position.y = h + t / 2;
  room.add(ceiling);

  // Four walls: [width, depth, x, z]
  const walls = [
    [w, t, 0, -d / 2],
    [w, t, 0, d / 2],
    [t, d, -w / 2, 0],
    [t, d, w / 2, 0],
  ];
  for (const [sx, sz, x, z] of walls) {
    const wall = new THREE.Mesh(new THREE.BoxGeometry(sx, h, sz), concrete);
    wall.position.set(x, h / 2, z);
    room.add(wall);
  }

  // A crate so there is something to look at and judge depth by.
  const crate = new THREE.Mesh(
    new THREE.BoxGeometry(1, 1, 1),
    new THREE.MeshStandardMaterial({ color: 0x6b5a3e, roughness: 0.9 })
  );
  crate.position.set(-2.5, 0.5, -2);
  crate.rotation.y = 0.4;
  room.add(crate);

  // Lighting: faint ambient so nothing is pitch black, plus one warm bulb.
  room.add(new THREE.HemisphereLight(0x8a8f99, 0x2a2622, 0.6));
  const bulb = new THREE.PointLight(0xffd9a0, 25, 14, 1.6);
  bulb.position.set(0, h - 0.4, 0);
  room.add(bulb);
  const bulbMesh = new THREE.Mesh(
    new THREE.SphereGeometry(0.08, 12, 8),
    new THREE.MeshBasicMaterial({ color: 0xffe2b0 })
  );
  bulbMesh.position.copy(bulb.position);
  room.add(bulbMesh);

  return room;
}
