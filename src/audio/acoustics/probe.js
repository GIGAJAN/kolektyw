// The "feeler" rays: from your head, ~40 rays spread evenly over a sphere, a few per frame,
// a full sweep about twice a second. Each sweep is turned by a random angle and wobbled a bit,
// so over time the rays cover everything instead of always hitting the same spots.
import { ACOUSTICS } from '../../data/acoustics.js';
import { castClosest, castHit } from './sceneCache.js';

const P = ACOUSTICS.probe;

export function createProbe() {
  const n = P.rays;
  // Fibonacci sphere: n directions spaced about evenly.
  const base = new Float32Array(n * 3);
  const golden = Math.PI * (3 - Math.sqrt(5));
  for (let i = 0; i < n; i++) {
    const y = 1 - (2 * (i + 0.5)) / n;
    const r = Math.sqrt(1 - y * y);
    base[i * 3] = Math.cos(golden * i) * r;
    base[i * 3 + 1] = y;
    base[i * 3 + 2] = Math.sin(golden * i) * r;
  }
  const probe = {
    n,
    dirs: new Float32Array(n * 3),   // this sweep's directions
    from: new Float32Array(n * 3),   // where each ray started (you move during a sweep)
    dist: new Float32Array(n),       // hit distance, -1 = nothing (open)
    mat: new Int32Array(n),
    cos: new Float32Array(n),        // how square-on the ray hit the surface (1 = head-on)
    next: 0,
    sweeps: 0,
  };
  let owed = 0;

  function newSweep() {
    const a = Math.random() * Math.PI * 2, c = Math.cos(a), s = Math.sin(a);
    for (let i = 0; i < n; i++) {
      const bx = base[i * 3], bz = base[i * 3 + 2];
      let x = bx * c - bz * s, y = base[i * 3 + 1], z = bx * s + bz * c;
      x += (Math.random() * 2 - 1) * P.jitter;
      y += (Math.random() * 2 - 1) * P.jitter;
      z += (Math.random() * 2 - 1) * P.jitter;
      const l = Math.hypot(x, y, z) || 1;
      probe.dirs[i * 3] = x / l; probe.dirs[i * 3 + 1] = y / l; probe.dirs[i * 3 + 2] = z / l;
    }
    probe.next = 0;
  }
  newSweep();
  let finished = false; // the last sweep is complete and was handed out; start a new one next frame

  // Cast this frame's share of rays (stopping at the deadline). Returns true when a sweep is complete.
  probe.step = (cache, pos, dt, deadline) => {
    if (finished) { finished = false; newSweep(); }
    owed = Math.min(n, owed + (n * dt) / P.sweepSeconds);
    let done = false;
    while (owed >= 1 && performance.now() < deadline) {
      owed -= 1;
      const i = probe.next, k = i * 3;
      probe.from[k] = pos.x; probe.from[k + 1] = pos.y; probe.from[k + 2] = pos.z;
      const t = castClosest(cache, pos.x, pos.y, pos.z, probe.dirs[k], probe.dirs[k + 1], probe.dirs[k + 2], P.maxDistance);
      probe.dist[i] = t;
      probe.mat[i] = t >= 0 ? castHit.mat : -1;
      probe.cos[i] = t >= 0 ? castHit.cos : 0;
      if (++probe.next >= n) {
        probe.sweeps++;
        finished = true; // analysed by the caller now; overwritten from next frame
        done = true;
        break;
      }
    }
    return done;
  };

  // Start over (a new place): the next sweep begins from scratch.
  probe.reset = () => { owed = 0; probe.sweeps = 0; finished = false; newSweep(); };
  return probe;
}
