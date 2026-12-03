// Real stairs to the next floor (#149). On the ground floor the stairwell gets
// a straight concrete run along one long wall: each step is a low solid box, so
// the walking code simply steps up them. Above the run there's a hole in the
// next floor's slab, with a railing round it except where you step off at the top.
const TREAD = 0.28;   // how deep each step is
const WIDTH = 1.1;    // how wide the run is
const LANDING = 0.6;  // free floor kept past the top step, so you can step off

// Pick a long wall with room for the run, away from the doorways. Returns the
// run's footprint and which way it climbs, or null if this stairwell can't fit one.
export function planStairRun({ room, rect, rng, T, rise }) {
  const r = rect(room);
  const steps = Math.ceil(rise / 0.18), length = steps * TREAD;
  const alongX = r.x1 - r.x0 > r.z1 - r.z0; // the run follows the room's long side
  const long = alongX ? r.x1 - r.x0 : r.z1 - r.z0;
  if (long < length + LANDING + 0.2) return null;
  const doorFree = (fp) => room.doors.every((d) => {
    const dx = Math.max(fp.x0 - d.x, 0, d.x - fp.x1), dz = Math.max(fp.z0 - d.z, 0, d.z - fp.z1);
    return Math.hypot(dx, dz) > 0.7;
  });
  const lo = alongX ? r.x0 : r.z0, hi = alongX ? r.x1 : r.z1;
  for (const side of rng.shuffle([0, 1])) {          // which long wall
    for (const up of rng.shuffle([1, -1])) {          // which end is the top
      // Slide along the wall until the run is clear of the doorways; the top end keeps a landing.
      const a0 = up > 0 ? lo + 0.2 : lo + LANDING, a1 = up > 0 ? hi - LANDING - length : hi - 0.2 - length;
      for (let a = a0; a <= a1 + 0.001; a += 0.25) {
        const b = a + length;
        const w0 = side === 0 ? (alongX ? r.z0 : r.x0) + T / 2 : (alongX ? r.z1 : r.x1) - T / 2 - WIDTH;
        const fp = alongX ? { x0: a, x1: b, z0: w0, z1: w0 + WIDTH } : { x0: w0, x1: w0 + WIDTH, z0: a, z1: b };
        if (doorFree(fp)) return { fp, alongX, up, side, steps, rise };
      }
    }
  }
  return null;
}

// The steps themselves (ground floor). box(x0, x1, y0, y1, z0, z1, mat, solid) from assemble.js.
export function buildStairRun(plan, box, mat) {
  const { fp, alongX, up, steps, rise } = plan;
  const step = rise / steps;
  for (let i = 0; i < steps; i++) {
    const top = step * (i + 1);
    // Step i counted from the bottom; `up` says which end that is.
    const s0 = up > 0 ? (alongX ? fp.x0 : fp.z0) + i * TREAD : (alongX ? fp.x1 : fp.z1) - (i + 1) * TREAD;
    const s1 = s0 + TREAD;
    if (alongX) box(s0, s1, 0, top, fp.z0, fp.z1, mat);
    else box(fp.x0, fp.x1, 0, top, s0, s1, mat);
  }
}

// The upper floor: its slab with a hole over the run, and a railing round the hole
// (open at the top end, where you arrive). Returns the hole, for keeping props away.
export function holeAndRailing(plan, room, rect, box, slabMat, railMat, FLOOR_TOP) {
  const r = rect(room), { fp, alongX, up, side } = plan;
  // Slab: the room minus the hole (up to four pieces), solid: you walk on it.
  const pieces = [
    { x0: r.x0, x1: r.x1, z0: r.z0, z1: fp.z0 }, { x0: r.x0, x1: r.x1, z0: fp.z1, z1: r.z1 },
    { x0: r.x0, x1: fp.x0, z0: fp.z0, z1: fp.z1 }, { x0: fp.x1, x1: r.x1, z0: fp.z0, z1: fp.z1 },
  ];
  for (const p of pieces) if (p.x1 - p.x0 > 0.01 && p.z1 - p.z0 > 0.01) box(p.x0, p.x1, -0.2, FLOOR_TOP, p.z0, p.z1, slabMat);
  // Railing: along the open long side (minus the last metre at the top), and across the bottom end.
  const H = 1.0, t = 0.05;
  const openSide = side === 0 ? 1 : 0; // the side away from the wall
  if (alongX) {
    const z = openSide ? fp.z1 : fp.z0;
    const [a, b] = up > 0 ? [fp.x0, fp.x1 - 1] : [fp.x0 + 1, fp.x1];
    box(a, b, FLOOR_TOP, H, z - t, z + t, railMat);
    const xEnd = up > 0 ? fp.x0 : fp.x1;
    box(xEnd - t, xEnd + t, FLOOR_TOP, H, fp.z0, fp.z1, railMat);
  } else {
    const x = openSide ? fp.x1 : fp.x0;
    const [a, b] = up > 0 ? [fp.z0, fp.z1 - 1] : [fp.z0 + 1, fp.z1];
    box(x - t, x + t, FLOOR_TOP, H, a, b, railMat);
    const zEnd = up > 0 ? fp.z0 : fp.z1;
    box(fp.x0, fp.x1, FLOOR_TOP, H, zEnd - t, zEnd + t, railMat);
  }
  return { ...fp };
}

// The ground floor's ceiling over the stairwell, with the same hole (not solid: just what you see).
export function ceilingWithHole(plan, room, rect, box, mat, y) {
  const r = rect(room), { fp } = plan;
  const pieces = [
    { x0: r.x0, x1: r.x1, z0: r.z0, z1: fp.z0 }, { x0: r.x0, x1: r.x1, z0: fp.z1, z1: r.z1 },
    { x0: r.x0, x1: fp.x0, z0: fp.z0, z1: fp.z1 }, { x0: fp.x1, x1: r.x1, z0: fp.z0, z1: fp.z1 },
  ];
  for (const p of pieces) if (p.x1 - p.x0 > 0.01 && p.z1 - p.z0 > 0.01) box(p.x0, p.x1, y, y + 0.15, p.z0, p.z1, mat, false);
}

