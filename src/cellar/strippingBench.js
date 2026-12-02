// The stripping bench: an old wooden workbench with a vise, a knife and a
// few lengths of cable already stripped down to bright copper.
import * as THREE from 'three';

export function createStrippingBench({ position, facing = 0 }) {
  const bench = new THREE.Group();
  bench.position.copy(position);
  bench.rotation.y = facing;

  const wood = new THREE.MeshStandardMaterial({ color: 0x6a4e33, roughness: 0.9 });
  const darkWood = new THREE.MeshStandardMaterial({ color: 0x4a3524, roughness: 0.9 });
  const iron = new THREE.MeshStandardMaterial({ color: 0x3c4146, roughness: 0.5, metalness: 0.7 });
  const copper = new THREE.MeshStandardMaterial({ color: 0xd9824a, roughness: 0.3, metalness: 0.85 });
  const insulation = new THREE.MeshStandardMaterial({ color: 0x1d1d1d, roughness: 0.8 });
  const add = (geo, mat, x, y, z) => {
    const m = new THREE.Mesh(geo, mat);
    m.position.set(x, y, z);
    m.castShadow = m.receiveShadow = true;
    bench.add(m);
    return m;
  };

  // Table: thick top, four legs, a shelf low down.
  const W = 1.4, D = 0.6, H = 0.86;
  add(new THREE.BoxGeometry(W, 0.06, D), wood, 0, H - 0.03, 0);
  for (const x of [-W / 2 + 0.06, W / 2 - 0.06]) {
    for (const z of [-D / 2 + 0.06, D / 2 - 0.06]) add(new THREE.BoxGeometry(0.07, H - 0.06, 0.07), darkWood, x, (H - 0.06) / 2, z);
  }
  add(new THREE.BoxGeometry(W - 0.1, 0.03, D - 0.1), darkWood, 0, 0.18, 0);

  // Vise bolted to the front-left corner.
  add(new THREE.BoxGeometry(0.16, 0.1, 0.12), iron, -0.45, H + 0.05, D / 2 - 0.08);
  add(new THREE.BoxGeometry(0.03, 0.12, 0.14), iron, -0.38, H + 0.11, D / 2 - 0.08);
  add(new THREE.BoxGeometry(0.03, 0.12, 0.14), iron, -0.52, H + 0.11, D / 2 - 0.08);
  const screw = add(new THREE.CylinderGeometry(0.012, 0.012, 0.3, 8), iron, -0.45, H + 0.06, D / 2 + 0.08);
  screw.rotation.x = Math.PI / 2;

  // A cable in the vise, half stripped: black at one end, bright copper at the other.
  const half = add(new THREE.CylinderGeometry(0.022, 0.022, 0.5, 10), insulation, -0.2, H + 0.12, D / 2 - 0.08);
  half.rotation.z = Math.PI / 2;
  const bare = add(new THREE.CylinderGeometry(0.014, 0.014, 0.35, 8), copper, 0.22, H + 0.12, D / 2 - 0.08);
  bare.rotation.z = Math.PI / 2;

  // Knife and a little bundle of stripped copper.
  add(new THREE.BoxGeometry(0.18, 0.012, 0.025), iron, 0.35, H + 0.007, 0.05).rotation.y = 0.5;
  add(new THREE.BoxGeometry(0.1, 0.022, 0.03), darkWood, 0.24, H + 0.012, 0.11).rotation.y = 0.5;
  for (let i = 0; i < 5; i++) {
    const wire = add(new THREE.CylinderGeometry(0.008, 0.008, 0.55, 6), copper, 0.2 + i * 0.012, H + 0.01, -0.15 + i * 0.01);
    wire.rotation.z = Math.PI / 2;
    wire.rotation.y = 0.2;
  }
  // Pile of stripped-off insulation under the bench.
  for (const [x, z] of [[0.3, 0.1], [0.45, -0.05], [0.2, -0.12]]) {
    add(new THREE.TorusGeometry(0.06, 0.012, 6, 12), insulation, x, 0.02, z).rotation.x = Math.PI / 2;
  }

  // A work lamp clamped to the back edge, so you can see what you're cutting.
  add(new THREE.CylinderGeometry(0.012, 0.012, 0.45, 6), iron, 0.55, H + 0.22, -D / 2 + 0.05);
  const shade = add(new THREE.ConeGeometry(0.09, 0.12, 12, 1, true), iron, 0.48, H + 0.42, -D / 2 + 0.1);
  shade.material = iron.clone();
  shade.material.side = THREE.DoubleSide;
  shade.rotation.z = 0.6;
  const bulb = new THREE.Mesh(new THREE.SphereGeometry(0.03, 10, 8), new THREE.MeshBasicMaterial({ color: 0xfff0c8 }));
  bulb.position.set(0.46, H + 0.38, -D / 2 + 0.1);
  bench.add(bulb);
  const lamp = new THREE.PointLight(0xffe2b0, 2.2, 2.5, 1.6);
  lamp.position.set(0.4, H + 0.33, -D / 2 + 0.12);
  bench.add(lamp);

  // What you bump into.
  const solid = new THREE.Mesh(new THREE.BoxGeometry(W, H, D), new THREE.MeshBasicMaterial({ visible: false }));
  solid.position.y = H / 2;
  bench.add(solid);
  bench.userData.solids = [solid];
  return { object: bench };
}
