// Runs tools/export_place.html in headless Chromium and saves <place>.glb + <place>.place.json
// into godot/places/<place>/. Needs the `playwright` package (not committed; CI and the dev machine have it).
//   node tools/godot-export/run_export.mjs cellar
//   node tools/godot-export/run_export.mjs depot --building warehouse   (one old building, see below)
// Offline machines: Three.js normally comes from jsdelivr. Point THREE_DIR at an unpacked
// three@0.160.0 npm package (the folder with build/ and examples/) and it is served from there instead:
//   curl -sL https://registry.npmjs.org/three/-/three-0.160.0.tgz | tar xz -C /some/dir   -> THREE_DIR=/some/dir/package
import { createRequire } from 'node:module';
import http from 'node:http';
import { readFile, mkdir, writeFile } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright'); // CommonJS lookup honours NODE_PATH, unlike an ES import

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const place = process.argv[2] || 'cellar';
// One old building as its own model: `node tools/godot-export/run_export.mjs depot --building warehouse`
// writes godot/places/depot6_old/warehouse.glb + warehouse.place.json (#461; the buildings are listed in tools/export_place.js BUILDINGS).
const bi = process.argv.indexOf('--building');
const building = bi > 0 ? process.argv[bi + 1] : null;
const THREE_DIR = process.env.THREE_DIR;
const OUT = path.join(ROOT, 'godot/places', building ? 'depot6_old' : place);
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.png': 'image/png', '.mp3': 'audio/mpeg', '.ogg': 'audio/ogg' };

// Tiny static server for the repo (the page uses ES modules, so file:// does not work).
const server = http.createServer(async (req, res) => {
  const file = path.join(ROOT, decodeURIComponent(new URL(req.url, 'http://x').pathname));
  if (!file.startsWith(ROOT) || !existsSync(file)) { res.writeHead(404); res.end(); return; }
  try { res.writeHead(200, { 'content-type': TYPES[path.extname(file)] || 'application/octet-stream' }); res.end(await readFile(file)); }
  catch { res.writeHead(404); res.end(); }
});
await new Promise((r) => server.listen(0, r));
const port = server.address().port;

const browser = await chromium.launch({ headless: true, args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const page = await browser.newPage({ acceptDownloads: true });
const errors = [];
page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
page.on('console', (m) => { if (m.type() === 'error') errors.push('console: ' + m.text()); });
if (THREE_DIR) {
  await page.route('https://cdn.jsdelivr.net/npm/three@0.160.0/**', async (route) => {
    const rel = new URL(route.request().url()).pathname.replace('/npm/three@0.160.0/', '');
    const f = path.join(THREE_DIR, rel);
    if (existsSync(f)) await route.fulfill({ body: await readFile(f), contentType: 'text/javascript' });
    else await route.abort();
  });
}

await mkdir(OUT, { recursive: true });
const saved = [];
page.on('download', async (d) => { const target = path.join(OUT, d.suggestedFilename()); await d.saveAs(target); saved.push(target); });
await page.goto(`http://localhost:${port}/tools/export_place.html?place=${place}${building ? '&building=' + building : ''}`);
await page.waitForFunction(() => window.exportDone || window.exportError, null, { timeout: 120000 });
const err = await page.evaluate(() => window.exportError);
const result = await page.evaluate(() => window.exportResult);
await new Promise((r) => setTimeout(r, 1500)); // let the downloads finish writing
await browser.close(); server.close();
if (err) { console.error('EXPORT FAILED\n' + err); process.exit(1); }
console.log(JSON.stringify({ saved, glbBytes: result.glbBytes, report: result.report }, null, 1));
if (errors.length) console.log('page errors:\n' + errors.join('\n'));
