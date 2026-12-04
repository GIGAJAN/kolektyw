// Debug only (?debug&scene=depot&navgraph): draws the walkable-points map (navGraph.js) just
// above the ground (and the office's two maps, officeNav.js, and the shed's and the hut's, shedNav.js / hutNav.js, at their floor levels), and each guard's and dog's current route in another colour. Never made
// in normal play. Colours are the moodboard's: concrete grey for the map, brass for routes.
import * as THREE from 'three';

const MAP = 0x8f8d84, ROUTE = 0xe0b25a, ROUTE2 = 0x9fdc7a, Y = 0.25;

export function createNavGraphDebug(scene, g, posts, office = null, interiors = []) {
  const group = new THREE.Group();
  for (const [graph, y] of [[g, Y], ...(office ? [[office.graph, Y + 0.3], [office.upperGraph, office.floors.upper.y + 0.3]] : []), ...interiors.map((n) => [n.graph, n.floor.y + 0.3])]) {
    const edges = [];
    graph.adj.forEach((list, i) => list.forEach((j) => {
      if (j < i) return;
      edges.push(graph.nodes[i].x, y, graph.nodes[i].z, graph.nodes[j].x, y, graph.nodes[j].z);
    }));
    const eg = new THREE.BufferGeometry();
    eg.setAttribute('position', new THREE.Float32BufferAttribute(edges, 3));
    group.add(new THREE.LineSegments(eg, new THREE.LineBasicMaterial({ color: MAP, transparent: true, opacity: 0.18, depthTest: false, fog: false })));
    const ng = new THREE.BufferGeometry();
    ng.setAttribute('position', new THREE.Float32BufferAttribute(graph.nodes.flatMap((n) => [n.x, y, n.z]), 3));
    group.add(new THREE.Points(ng, new THREE.PointsMaterial({ color: ROUTE2, size: 0.3, depthTest: false, fog: false })));
  }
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
  if (typeof window !== 'undefined') window.__nav = { graph: g, posts, office };   // for the browser checks
  return {
    update() {
      for (const { p, o, geo } of routes) {
        const a0 = p.paths.get(o.position), b0 = p.innerPaths?.get(o.position);   // the yard's route or the office's: the fresher one
        const st = b0 && (!a0 || b0.at > a0.at) ? b0 : a0;
        if (!st?.path) { geo.setDrawRange(0, 0); continue; }
        const a = geo.attributes.position.array;
        let k = 0;
        const y = (st.y ?? 0) + Y + 0.1;   // (the office's routes carry their storey's floor height)
        a[k++] = o.position.x; a[k++] = y; a[k++] = o.position.z;
        for (let i = st.i; i < st.path.length && k < a.length - 3; i++) { a[k++] = st.path[i].x; a[k++] = y; a[k++] = st.path[i].z; }
        geo.setDrawRange(0, k / 3);
        geo.attributes.position.needsUpdate = true;
      }
    },
  };
}
