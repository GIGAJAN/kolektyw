// Obstacles in a grid: the map is cut into squares (AI_LEVELS.gridCell, 10 m) and each square knows which boxes
// touch it. A sight ray then tests only the few boxes in the squares it crosses, not every box on the map.
// The answers are the same as looping over all boxes (selfCheck() proves it on random rays, ?debug).
// Works for the flat rectangles {x0, z0, x1, z1} (navObstacles.js) and for THREE.Box3 (crates), by `bounds`.

const rectBounds = (b) => b;
export const box3Bounds = (b) => ({ x0: b.min.x, z0: b.min.z, x1: b.max.x, z1: b.max.z });

/**
 * @param {Array} items  the boxes (must not move after this)
 * @param {Object} o     { cell: square size in m, bounds: item -> {x0, z0, x1, z1}, pad: m the boxes are grown by }
 * @returns {{ query(a, b): Array, items: Array }} query(a, b) = every box that can touch the segment a -> b (x, z used),
 *   each once, in a shared array that the next query overwrites. `items` = all boxes (for code that wants the plain list).
 */
export function buildGrid(items, { cell = 10, bounds = rectBounds, pad = 0.5 } = {}) {
  const cells = new Map();
  const key = (cx, cz) => (cx + 4096) * 8192 + (cz + 4096);
  items.forEach((it, i) => {
    const r = bounds(it);
    const cx0 = Math.floor((r.x0 - pad) / cell), cx1 = Math.floor((r.x1 + pad) / cell);
    const cz0 = Math.floor((r.z0 - pad) / cell), cz1 = Math.floor((r.z1 + pad) / cell);
    for (let cx = cx0; cx <= cx1; cx++) {
      for (let cz = cz0; cz <= cz1; cz++) {
        const k = key(cx, cz);
        let list = cells.get(k);
        if (!list) cells.set(k, list = []);
        list.push(i);
      }
    }
  });
  const stamp = new Uint32Array(items.length);
  let qid = 0;
  const out = [];

  // Walk the squares the segment crosses (a grid walk, one square at a time) and collect their boxes once each.
  function query(a, b) {
    out.length = 0;
    qid++;
    const ax = a.x / cell, az = a.z / cell, bx = b.x / cell, bz = b.z / cell;
    let cx = Math.floor(ax), cz = Math.floor(az);
    const ex = Math.floor(bx), ez = Math.floor(bz);
    const dx = bx - ax, dz = bz - az;
    const sx = dx > 0 ? 1 : -1, sz = dz > 0 ? 1 : -1;
    const tdx = dx !== 0 ? Math.abs(1 / dx) : Infinity, tdz = dz !== 0 ? Math.abs(1 / dz) : Infinity;
    let tx = dx !== 0 ? ((dx > 0 ? cx + 1 - ax : ax - cx) * tdx) : Infinity;
    let tz = dz !== 0 ? ((dz > 0 ? cz + 1 - az : az - cz) * tdz) : Infinity;
    for (let guard = 0; guard < 4096; guard++) {
      const list = cells.get(key(cx, cz));
      if (list) for (let n = 0; n < list.length; n++) { const i = list[n]; if (stamp[i] !== qid) { stamp[i] = qid; out.push(items[i]); } }
      if ((cx === ex && cz === ez) || Math.min(tx, tz) > 1) break;   // reached the far end (the second test guards against rounding)
      if (tx < tz) { cx += sx; tx += tdx; } else { cz += sz; tz += tdz; }
    }
    return out;
  }
  return { query, items, cell };
}

/**
 * Debug self-check: the same random rays against the grid and against every box. Returns the number of boxes the grid
 * missed (must be 0). `hitsBox(a, b, box)` is the exact test the game uses.
 */
export function selfCheck(grid, { rays = 3000, area, hitsBox, bounds = rectBounds }) {
  let missed = 0, tested = 0;
  const a = { x: 0, z: 0 }, b = { x: 0, z: 0 };
  for (let n = 0; n < rays; n++) {
    a.x = area.x0 + Math.random() * (area.x1 - area.x0); a.z = area.z0 + Math.random() * (area.z1 - area.z0);
    const len = 2 + Math.random() * 60, ang = Math.random() * Math.PI * 2;
    b.x = a.x + Math.cos(ang) * len; b.z = a.z + Math.sin(ang) * len;
    const near = new Set(grid.query(a, b));
    for (const box of grid.items) { tested++; if (hitsBox(a, b, bounds(box)) && !near.has(box)) missed++; }
  }
  return { missed, tested };
}
