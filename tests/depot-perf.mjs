// Depot perf table (#370): opens ?debug&scene=<scene>, puts the camera at fixed viewpoints and prints
// draw calls, triangles and median frame time (mean over ~2 s) per viewpoint. Headless = software rendering, so the
// frame ms is only good for comparing before/after, not as a real fps figure.
// Run: node tests/depot-perf.mjs [--scene depot] [--base http://localhost:8000]   (needs `playwright`, not committed)
// No internet to cdn.jsdelivr.net? THREE_DIR=/path/to/three-package serves three@0.160.0 from disk.
import { chromium } from 'playwright';
import { readFileSync, existsSync, statSync } from 'node:fs';
import { join, extname } from 'node:path';

// Viewpoints per scene: [name, x, z, yaw]. Yaw 0 looks towards -z, PI/2 towards -x, PI towards +z, -PI/2 towards +x.
const VIEWPOINTS = {
  depot: [
    ['east gate', 95, 2, Math.PI / 2],
    ['works hall middle', -87, 129, Math.PI],
    ['station platform', -5, -3.3, -Math.PI / 2],
    ['wagon graveyard', 36, 103, -Math.PI / 2],
    ['warehouse', 15, 19, -Math.PI / 2],
  ],
  // docs/DEPOT6_BUILD.md section 2. The tunnel (stage 5) stays null until it exists.
  depot6: [
    ['east gate', 24, 33, Math.PI / 2],
    ['transfer table middle', -19, 42, 0],
    ['wagon hall inside', -40, 42, Math.PI / 2],
    ['back-rooms corridor', -40, 56.2, Math.PI / 2],
    ['tunnel', null, null, 0],
    ['foundry', -38, 125, 0],
    ['north office', -60, 150, Math.PI / 2],
    ['garage alley', 36, 67, -Math.PI / 2],
    ['station platform', -5, -3.3, -Math.PI / 2],
    ['locomotive shed', 76, -16, Math.PI / 2],
  ],
};

const arg = (k, d) => { const i = process.argv.indexOf(k); return i > 0 ? process.argv[i + 1] : d; };
const SCENE = arg('--scene', 'depot');
const BASE = arg('--base', 'http://localhost:8000');
const THREE_DIR = process.env.THREE_DIR;
const points = (VIEWPOINTS[SCENE] || []).filter((p) => p[1] !== null);
if (!points.length) { console.error(`No viewpoints with coordinates for scene "${SCENE}".`); process.exit(1); }

const browser = await chromium.launch({
  headless: true,
  args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
});
const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
if (THREE_DIR) {
  const types = { '.js': 'text/javascript', '.json': 'application/json' };
  await page.route('https://cdn.jsdelivr.net/npm/three@0.160.0/**', (route) => {
    const f = join(THREE_DIR, new URL(route.request().url()).pathname.replace('/npm/three@0.160.0/', ''));
    if (existsSync(f) && statSync(f).isFile()) route.fulfill({ body: readFileSync(f), contentType: types[extname(f)] || 'text/plain', headers: { 'access-control-allow-origin': '*' } });
    else route.fulfill({ status: 404, body: '' });
  });
}
const fail = (m) => { console.error('FAIL: ' + m); browser.close().then(() => process.exit(1)); };
page.on('pageerror', (e) => console.error('page error:', e.message));

await page.goto(`${BASE}/?debug&scene=${SCENE}`, { waitUntil: 'load', timeout: 90000 });
await page.waitForFunction(() => window.__z?.places, null, { timeout: 60000 }).catch(() => fail('game did not start (window.__z missing)'));

// Is anything drawing? The perf hook counts frames; a hidden browser draws none.
const frameCheck = await page.evaluate(async (scene) => {
  const z = window.__z, perf = z.places[scene]?.perf;
  if (!perf) return 'no place.perf for scene ' + scene;
  let n = 0; const t0 = performance.now();
  await new Promise((res) => { const f = () => { n++; performance.now() - t0 < 1000 ? requestAnimationFrame(f) : res(); }; requestAnimationFrame(f); });
  return n < 3 ? `only ${n} animation frames in 1 s (hidden browser?)` : (perf.stats().hooked ? '' : 'scene never rendered (perf.hooked false)');
}, SCENE);
if (frameCheck) fail(frameCheck);

const rows = [];
for (const [name, x, z, yaw] of points) {
  const r = await page.evaluate(async ([x, z, yaw, scene]) => {
    const { camera, THREE, places } = window.__z;
    const eye = camera.position.y || 1.7;
    const perf = places[scene].perf;
    // Measure frame times from the animation loop itself; set the pose every frame so the game can't move us.
    const dts = []; let last = performance.now(); const t0 = last;
    await new Promise((res) => {
      const f = (now) => {
        camera.position.set(x, eye, z);
        camera.quaternion.setFromEuler(new THREE.Euler(0, yaw, 0, 'YXZ'));
        if (now - t0 > 800) dts.push(now - last); // first 0.8 s: let zones switch and settle
        last = now;
        now - t0 < 2800 ? requestAnimationFrame(f) : res();
      };
      requestAnimationFrame(f);
    });
    const mean = dts.reduce((a, b) => a + b, 0) / (dts.length || 1); // mean, not median: frames come in 16.7 ms steps
    const s = perf.stats();
    return { calls: s.calls, tris: s.tris, ms: mean, n: dts.length };
  }, [x, z, yaw, SCENE]);
  if (!r.n) fail(`no frames at "${name}"`);
  rows.push({ name, ...r });
}
await browser.close();

const pad = (s, n) => String(s).padEnd(n), lpad = (s, n) => String(s).padStart(n);
console.log(`\nscene: ${SCENE}  (headless software rendering: compare runs, the absolute ms means little)`);
console.log(`${pad('viewpoint', 20)} | ${lpad('draws', 6)} | ${lpad('tris', 9)} | ${lpad('frame ms', 8)}`);
for (const r of rows) console.log(`${pad(r.name, 20)} | ${lpad(r.calls, 6)} | ${lpad(r.tris, 9)} | ${lpad(r.ms.toFixed(1), 8)}`);
