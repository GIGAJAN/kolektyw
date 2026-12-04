// Debug only (?debug&scene=depot&navgraph): draws the walkable-points map (navGraph.js) just
// above the ground, and each guard's and dog's current route in another colour. Never made
// in normal play. Colours are the moodboard's: concrete grey for the map, brass for routes.
import * as THREE from 'three';

const MAP = 0x8f8d84, ROUTE = 0xe0b25a, ROUTE2 = 0x9fdc7a, Y = 0.25;

export function createNavGraphDebug(scene, g, posts) {
  const group = new THREE.Group();
  const edges = [];
  g.adj.forEach((list, i) => list.forEach((j) => {
    if (j < i) return;
    edges.push(g.nodes[i].x, Y, g.nodes[i].z, g.nodes[j].x, Y, g.nodes[j].z);
  }));
  const eg = new THREE.BufferGeometry();
  eg.setAttribute('position', new THREE.Float32BufferAttribute(edges, 3));
  group.add(new THREE.LineSegments(eg, new THREE.LineBasicMaterial({ color: MAP, transparent: true, opacity: 0.18, depthTest: false, fog: false })));
  const ng = new THREE.BufferGeometry();
  ng.setAttribute('position', new THREE.Float32BufferAttribute(g.nodes.flatMap((n) => [n.x, Y, n.z]), 3));
  group.add(new THREE.Points(ng, new THREE.PointsMaterial({ color: ROUTE2, size: 0.3, depthTest: false, fog: false })));
  // One line per walker (guard or dog): where he is -> the waypoints still ahead.
  const routes = [];
  for (const p of posts) for (const o of [p.guard, p.dog]) {
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.BufferAttribute(new Float32Array(3 * 40), 3));
    geo.setDrawRange(0, 0);
    const line = new THREE.Line(geo, new THREE.LineBasicMaterial({ color: o === p.guard ? ROUTE : ROUTE2, depthTest: false, fog: false }));
    line.frustumCulled = false;
    group.add(line);
    routes.push({ p, o, geo });
  }
  group.renderOrder = 999;
  scene.add(group);
  if (typeof window !== 'undefined') window.__nav = { graph: g, posts };   // for the browser checks
  return {
    update() {
      for (const { p, o, geo } of routes) {
        const st = p.paths.get(o.position);
        if (!st?.path) { geo.setDrawRange(0, 0); continue; }
        const a = geo.attributes.position.array;
        let k = 0;
        a[k++] = o.position.x; a[k++] = Y + 0.1; a[k++] = o.position.z;
        for (let i = st.i; i < st.path.length && k < a.length - 3; i++) { a[k++] = st.path[i].x; a[k++] = Y + 0.1; a[k++] = st.path[i].z; }
        geo.setDrawRange(0, k / 3);
        geo.attributes.position.needsUpdate = true;
      }
    },
  };
}
