// Depot plan 6, path helpers: walk a track from curved pieces, or draw a straight line of points.
// Moved here from tools/depot-plan/geometry.js so the game's depot6 generator can use them too.

/** Walk a track made of pieces [length, curvature]; curvature > 0 turns left (anticlockwise). */
export function walk(x, z, head, pieces, step = 0.5) {
  const pts = [{ x, z, head, k: 0 }];
  for (const [len, k] of pieces) {
    const n = Math.max(1, Math.ceil(len / step));
    const ds = len / n;
    for (let i = 0; i < n; i++) {
      const h2 = head + k * ds;
      const hm = (head + h2) / 2;
      x += Math.cos(hm) * ds;
      z += Math.sin(hm) * ds;
      head = h2;
      pts.push({ x, z, head, k });
    }
  }
  return pts;
}

export function line(x0, z0, x1, z1, step = 0.5) {
  const n = Math.max(1, Math.ceil(Math.hypot(x1 - x0, z1 - z0) / step));
  const head = Math.atan2(z1 - z0, x1 - x0), pts = [];
  for (let i = 0; i <= n; i++) pts.push({ x: x0 + (x1 - x0) * i / n, z: z0 + (z1 - z0) * i / n, head, k: 0 });
  return pts;
}
