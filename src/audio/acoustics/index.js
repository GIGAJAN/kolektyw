// The acoustics engine (#184, docs/ACOUSTICS.md): every frame, a few feeler rays measure the
// room around you, a few sounds are checked for walls in between, and when the room has
// changed enough a new echo is built (a chunk per frame) and faded in.
// The wiring of the sounds themselves is in routing.js (hooked into src/audio/audio.js).
// Start once from main.js: startAcoustics({ views, camera }).
import * as THREE from 'three';
import { ACOUSTICS } from '../../data/acoustics.js';
import { reverbContext, reverbScene, setImpulse, sources } from './routing.js';
import { buildCache, watchCache } from './sceneCache.js';
import { createProbe } from './probe.js';
import { createSpace } from './space.js';
import { buildNoise, noiseReady, synthIR } from './impulse.js';
import { createOcclusion } from './occlusion.js';
import { ACOUSTICS_DEBUG, createDebugView } from './debugView.js';

const C = ACOUSTICS.scene, P = ACOUSTICS.probe, IR = ACOUSTICS.ir;
const rel = (a, b) => Math.abs(a - b) / Math.max(Math.abs(b), 0.05);

export function startAcoustics({ views, camera }) {
  const probe = createProbe();
  const space = createSpace();
  const occlusion = createOcclusion();
  const debug = ACOUSTICS_DEBUG ? createDebugView(probe) : null;
  const stats = { space, cache: null, occluded: 0, total: 0, irBuilds: 0, irAge: 0, ms: 0 };
  const pos = new THREE.Vector3();

  let scene = null;        // the place we're measuring
  let cache = null;        // its ray-test cache (null while building)
  let buildJob = null, buildFor = null, sinceBuild = 0;
  let noiseJob = null, irJob = null;
  let lastIR = -Infinity;
  // What the current echo was built from (to tell when the room changed enough).
  const built = { valid: false, rt: [0, 0, 0], enclosure: 0, mfp: 0, near: 0, slapOn: false, slapD: 0 };

  function startBuild(s) {
    buildJob = buildCache(s);
    buildJob.next(); // collects the candidate objects
    buildFor = s;
    sinceBuild = 0;
  }

  const nearest = () => {
    let d = Infinity;
    for (let k = 0; k < space.refl.count; k++) d = Math.min(d, space.refl.d[k]);
    return Number.isFinite(d) ? d : 0;
  };

  function roomChanged() {
    if (!built.valid) return true;
    const ch = IR.change;
    return rel(space.rt60[1], built.rt[1]) > ch || rel(space.rt60[0], built.rt[0]) > ch * 1.5 || rel(space.rt60[2], built.rt[2]) > ch * 1.5
      || Math.abs(space.enclosure - built.enclosure) > 0.1 || rel(space.mfp, built.mfp) > 0.25 || rel(nearest(), built.near) > 0.3
      || space.slap.on !== built.slapOn || (space.slap.on && rel(space.slap.d, built.slapD) > 0.15);
  }

  function maybeBuildEcho(ctx) {
    const now = performance.now() / 1000;
    if (irJob || !noiseReady() || now - lastIR < IR.minInterval || !roomChanged()) return;
    lastIR = now;
    built.valid = true;
    for (let b = 0; b < 3; b++) built.rt[b] = space.rt60[b];
    built.enclosure = space.enclosure; built.mfp = space.mfp; built.near = nearest();
    built.slapOn = space.slap.on; built.slapD = space.slap.d;
    irJob = synthIR(space, ctx);
  }

  views.onFrame((dt) => {
    const ctx = reverbContext();
    if (!ctx || ctx.state !== 'running' || !(dt > 0)) return; // nothing to hear yet (before the first click)
    const t0 = performance.now();
    const s = reverbScene();
    if (!s) return;

    // A new place: start measuring from scratch.
    if (s !== scene) {
      scene = s;
      cache = null;
      startBuild(s);
      probe.reset();
      space.reset();
      built.valid = false;
      lastIR = -Infinity;
      irJob = null; // an echo half-built for the old place is no use
    }
    if (buildJob) {
      const r = buildJob.next(t0 + C.buildMsPerFrame);
      if (r.done) {
        if (buildFor === scene) cache = r.value;
        buildJob = null;
      }
    } else if ((sinceBuild += dt) > C.rebuildEvery) startBuild(scene); // the old cache stays in use meanwhile

    if (!noiseReady()) (noiseJob ??= buildNoise()).next();

    const deadline = performance.now() + P.msPerFrame;
    camera.getWorldPosition(pos);
    if (cache) {
      watchCache(cache);
      if (probe.step(cache, pos, dt, deadline)) {
        space.update(probe, cache.place);
        maybeBuildEcho(ctx);
      }
    }
    occlusion.update(cache, scene, pos, ctx.currentTime, deadline);

    if (irJob) {
      const r = irJob.next();
      if (r.done) {
        irJob = null;
        setImpulse(r.value);
        stats.irBuilds++;
      }
    }

    const ms = performance.now() - t0;
    stats.ms += (ms - stats.ms) * 0.05;
    if (debug) {
      stats.cache = cache;
      stats.occluded = occlusion.occluded(scene);
      stats.total = sources.reduce((n, x) => n + (x.scene === scene ? 1 : 0), 0);
      stats.irAge = performance.now() / 1000 - lastIR;
      debug.update(scene, dt, stats);
    }
  });
}
