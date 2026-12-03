// A small ray-test accelerator for one geometry (a "bounding volume hierarchy": the
// triangles sorted into nested boxes, so a ray only checks the few triangles near it).
// Three's own Raycaster tests every triangle of a mesh and allocates objects per hit;
// merged scenery has thousands of triangles, so we keep our own, built once per geometry
// and shared by every mesh/instance that uses it. Rays are given in the geometry's local
// space; the ray parameter t is the same as in world space (affine transform, unnormalised dir).

const LEAF = 8;               // triangles per leaf box
const cache = new WeakMap();  // geometry -> bvh (or { empty: true })
const stack = new Int32Array(256);

// Result of the last closest-hit test.
export const hit = { t: 0, cos: 1 };

// The BVH for a geometry, building it if needed. Returns null for unusable geometry.
// Build cost is roughly proportional to the triangle count (a few ms for 10k triangles).
export function geometryBVH(geometry, maxTris) {
  const pos = geometry?.attributes?.position;
  if (!pos) return null;
  const cached = cache.get(geometry);
  if (cached && cached.version === pos.version) return cached.empty ? null : cached;
  const index = geometry.index;
  const tris = Math.floor((index ? index.count : pos.count) / 3);
  if (tris === 0 || tris > maxTris) {
    cache.set(geometry, { version: pos.version, empty: true });
    return null;
  }
  const bvh = build(pos, index, tris);
  bvh.version = pos.version;
  cache.set(geometry, bvh);
  return bvh;
}

export const bvhCost = (geometry) => {
  const pos = geometry?.attributes?.position;
  return pos ? Math.floor((geometry.index ? geometry.index.count : pos.count) / 3) : 0;
};

function build(pos, index, n) {
  const raw = new Float32Array(n * 9);
  const cen = new Float32Array(n * 3);
  const order = new Int32Array(n);
  for (let t = 0; t < n; t++) {
    for (let k = 0; k < 3; k++) {
      const vi = index ? index.getX(t * 3 + k) : t * 3 + k;
      raw[t * 9 + k * 3] = pos.getX(vi);
      raw[t * 9 + k * 3 + 1] = pos.getY(vi);
      raw[t * 9 + k * 3 + 2] = pos.getZ(vi);
    }
    for (let a = 0; a < 3; a++) cen[t * 3 + a] = (raw[t * 9 + a] + raw[t * 9 + 3 + a] + raw[t * 9 + 6 + a]) / 3;
    order[t] = t;
  }
  const maxNodes = 4 * Math.ceil(n / LEAF) + 4;
  const bounds = new Float32Array(maxNodes * 6);
  const info = new Int32Array(maxNodes * 3); // [left child (-1 = leaf), first triangle, count]
  let nodes = 1;
  info[0] = -1; info[1] = 0; info[2] = n;
  const todo = [0];
  while (todo.length) {
    const node = todo.pop();
    const start = info[node * 3 + 1], count = info[node * 3 + 2];
    // Node box from the triangles' corners; centroid box to pick the split axis.
    let x0 = Infinity, y0 = Infinity, z0 = Infinity, x1 = -Infinity, y1 = -Infinity, z1 = -Infinity;
    let cx0 = Infinity, cy0 = Infinity, cz0 = Infinity, cx1 = -Infinity, cy1 = -Infinity, cz1 = -Infinity;
    for (let i = start; i < start + count; i++) {
      const t = order[i];
      for (let k = 0; k < 9; k += 3) {
        const x = raw[t * 9 + k], y = raw[t * 9 + k + 1], z = raw[t * 9 + k + 2];
        if (x < x0) x0 = x; if (x > x1) x1 = x;
        if (y < y0) y0 = y; if (y > y1) y1 = y;
        if (z < z0) z0 = z; if (z > z1) z1 = z;
      }
      const cx = cen[t * 3], cy = cen[t * 3 + 1], cz = cen[t * 3 + 2];
      if (cx < cx0) cx0 = cx; if (cx > cx1) cx1 = cx;
      if (cy < cy0) cy0 = cy; if (cy > cy1) cy1 = cy;
      if (cz < cz0) cz0 = cz; if (cz > cz1) cz1 = cz;
    }
    const b = node * 6;
    bounds[b] = x0; bounds[b + 1] = y0; bounds[b + 2] = z0; bounds[b + 3] = x1; bounds[b + 4] = y1; bounds[b + 5] = z1;
    const ex = cx1 - cx0, ey = cy1 - cy0, ez = cz1 - cz0;
    if (count <= LEAF || Math.max(ex, ey, ez) <= 1e-6 || nodes + 2 > maxNodes) continue; // stays a leaf
    const axis = ex >= ey && ex >= ez ? 0 : ey >= ez ? 1 : 2;
    const half = count >> 1;
    select(order, cen, axis, start, start + count - 1, start + half);
    const left = nodes;
    nodes += 2;
    info[node * 3] = left;
    info[left * 3] = -1; info[left * 3 + 1] = start; info[left * 3 + 2] = half;
    info[left * 3 + 3] = -1; info[left * 3 + 4] = start + half; info[left * 3 + 5] = count - half;
    todo.push(left, left + 1);
  }
  // Triangles stored in leaf order, so a leaf reads one contiguous block.
  const verts = new Float32Array(n * 9);
  for (let i = 0; i < n; i++) verts.set(raw.subarray(order[i] * 9, order[i] * 9 + 9), i * 9);
  return { bounds, info, verts, tris: n };
}

// Quickselect: put the k-th smallest (by centroid on axis) at k, smaller ones before it.
function select(order, cen, axis, lo, hi, k) {
  while (hi > lo) {
    const pivot = cen[order[(lo + hi) >> 1] * 3 + axis];
    let i = lo, j = hi;
    while (i <= j) {
      while (cen[order[i] * 3 + axis] < pivot) i++;
      while (cen[order[j] * 3 + axis] > pivot) j--;
      if (i <= j) { const s = order[i]; order[i] = order[j]; order[j] = s; i++; j--; }
    }
    if (k <= j) hi = j;
    else if (k >= i) lo = i;
    else return;
  }
}

// Ray against an axis-aligned box stored at b[i..i+5]. Returns the entry distance (>= 0) or -1.
export function slab(b, i, ox, oy, oz, ix, iy, iz, tMax) {
  let t1 = (b[i] - ox) * ix, t2 = (b[i + 3] - ox) * ix;
  let tn = t1 < t2 ? t1 : t2, tf = t1 < t2 ? t2 : t1;
  t1 = (b[i + 1] - oy) * iy; t2 = (b[i + 4] - oy) * iy;
  tn = Math.max(tn, t1 < t2 ? t1 : t2); tf = Math.min(tf, t1 < t2 ? t2 : t1);
  t1 = (b[i + 2] - oz) * iz; t2 = (b[i + 5] - oz) * iz;
  tn = Math.max(tn, t1 < t2 ? t1 : t2); tf = Math.min(tf, t1 < t2 ? t2 : t1);
  if (tf < 0 || tn > tf || tn > tMax) return -1;
  return tn > 0 ? tn : 0;
}

export const inv = (d) => 1 / (Math.abs(d) < 1e-12 ? (d < 0 ? -1e-12 : 1e-12) : d);

// countMode false: the closest hit in (tMin, tMax) -> its t (and hit.cos), or -1.
// countMode true: how many triangles the segment (tMin, tMax) crosses.
export function rayBVH(bvh, ox, oy, oz, dx, dy, dz, tMin, tMax, countMode) {
  const { bounds, info, verts } = bvh;
  const ix = inv(dx), iy = inv(dy), iz = inv(dz);
  let best = tMax, found = false, count = 0, cos = 1;
  let sp = 0;
  stack[sp++] = 0;
  while (sp > 0) {
    const node = stack[--sp];
    if (slab(bounds, node * 6, ox, oy, oz, ix, iy, iz, best) < 0) continue;
    const left = info[node * 3];
    if (left >= 0) {
      if (sp < stack.length - 2) { stack[sp++] = left; stack[sp++] = left + 1; }
      continue;
    }
    const end = (info[node * 3 + 1] + info[node * 3 + 2]) * 9;
    for (let v = info[node * 3 + 1] * 9; v < end; v += 9) {
      // Möller–Trumbore, both faces.
      const ax = verts[v], ay = verts[v + 1], az = verts[v + 2];
      const e1x = verts[v + 3] - ax, e1y = verts[v + 4] - ay, e1z = verts[v + 5] - az;
      const e2x = verts[v + 6] - ax, e2y = verts[v + 7] - ay, e2z = verts[v + 8] - az;
      const px = dy * e2z - dz * e2y, py = dz * e2x - dx * e2z, pz = dx * e2y - dy * e2x;
      const det = e1x * px + e1y * py + e1z * pz;
      if (det > -1e-14 && det < 1e-14) continue;
      const id = 1 / det;
      const sx = ox - ax, sy = oy - ay, sz = oz - az;
      const u = (sx * px + sy * py + sz * pz) * id;
      if (u < 0 || u > 1) continue;
      const qx = sy * e1z - sz * e1y, qy = sz * e1x - sx * e1z, qz = sx * e1y - sy * e1x;
      const w = (dx * qx + dy * qy + dz * qz) * id;
      if (w < 0 || u + w > 1) continue;
      const t = (e2x * qx + e2y * qy + e2z * qz) * id;
      if (t <= tMin || t >= best) continue;
      if (countMode) { count++; continue; }
      best = t; found = true;
      const nx = e1y * e2z - e1z * e2y, ny = e1z * e2x - e1x * e2z, nz = e1x * e2y - e1y * e2x;
      const nl = Math.sqrt(nx * nx + ny * ny + nz * nz) * Math.sqrt(dx * dx + dy * dy + dz * dz);
      cos = nl > 0 ? Math.abs(nx * dx + ny * dy + nz * dz) / nl : 1;
    }
  }
  if (countMode) return count;
  if (!found) return -1;
  hit.t = best; hit.cos = cos;
  return best;
}
