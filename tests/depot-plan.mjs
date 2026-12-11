// Depot plan check: the plan in tools/depot-plan/ must pass all its automatic checks, and the checks
// themselves must still catch mistakes (each "breakage" below spoils a copy of the plan on purpose).
// Last, the plan page is opened in a browser: it must draw without errors and with no labels on top
// of each other. Expects the repo served at http://localhost:8000/ (see smoke.yml).
// Run: node tests/depot-plan.mjs   (needs `playwright` installed, not committed)
import { chromium } from 'playwright';

const plan = await import('../tools/depot-plan/plan6.js');
const { runChecks } = await import('../tools/depot-plan/checks.js');
const failures = [];

// 1. The plan as it is: no problems.
const t0 = Date.now();
const { bad, done } = runChecks(plan);
for (const b of bad) failures.push(`plan: ${b.group}: ${b.msg}`);
console.log(`plan: ${done.length} checks, ${bad.length} problems (${Date.now() - t0} ms)`);

// 2. Breakages: each one must be reported by the checks. Tracks are shared (nothing here moves them).
const copy = () => { const p = structuredClone({ ...plan, TRACKS: [] }); p.TRACKS = plan.TRACKS; return p; };
const item = (p, id) => p.ITEMS.find((i) => i.id === id);
const BREAK = {
  'building on a road': (p) => { item(p, 'garaz').parts[0].z0 = 106; },
  'store 1 m from the fence': (p) => { item(p, 'magMat').parts[0].x1 = 26; },
  'shed on the siding': (p) => { Object.assign(item(p, 'trafo').rect, { x0: 30, x1: 36, z0: 12, z1: 16 }); },
  'tree on a road': (p) => { p.TREES[0] = [-60, 130]; },
  'gate leading nowhere': (p) => { p.FENCES[1].gates.push({ at: [70, 55], w: 4, label: 'x' }); },
  'footbridge stairs at the platform edge': (p) => { p.BRIDGE.stairs[1].rect = { x0: 22.6, x1: 30.6, z0: -4.7, z1: -2.9 }; },
  'dead-end road without turning': (p) => { p.ROADS = p.ROADS.filter((r) => r.id !== 'oilTurn'); },
  'paint store by the paint shop': (p) => { Object.assign(item(p, 'magFarb').rect, { x0: -73, x1: -66 }); },
  'forge at the table pit': (p) => { const k = item(p, 'kuznia'); delete k.parts; k.rect = { x0: -42, x1: -24, z0: 72, z1: 90 }; },
  'tunnel with a blind end': (p) => { p.UNDER.tunnels[0].rect.z0 = 39.5; },
  'stairs down missing the tunnel': (p) => { p.UNDER.stairs[0].rect = { x0: -40, x1: -35, z0: 54, z1: 55.2 }; },
  'wagon off its track': (p) => { p.WAGONS[0].x0 = 55; },
  'raised floor with no way up': (p) => { p.STAIRS_UP = p.STAIRS_UP.filter((s) => s.id !== 'stZap'); },
  'hall track without a gate': (p) => { const h = item(p, 'halaWag'); h.doors = h.doors.filter((d) => !(d[4] === 'gate' && d[1] < 42 && d[3] > 42)); },
  'building without a door': (p) => { delete item(p, 'socjal').doors; },
  'exit too far away': (p) => { const w = item(p, 'warsztaty'); w.doors = w.doors.filter((d) => d[0] !== -42); },
  'door off the wall': (p) => { item(p, 'halaLok').doors.push([-60, 65, -60, 66]); },
  'table pit side by the fence': (p) => { item(p, 'table').deadEnd = 'z1'; },
};
let caught = 0;
for (const [name, spoil] of Object.entries(BREAK)) {
  const p = copy();
  spoil(p);
  const found = runChecks(p).bad;
  if (found.length) caught++; else failures.push(`breakage not caught: ${name}`);
}
console.log(`breakages caught: ${caught} of ${Object.keys(BREAK).length}`);

// 3. The page: draws, no errors, no labels covering each other (that check runs in the drawing).
const browser = await chromium.launch({ headless: true });
const page = await browser.newPage();
page.on('pageerror', (e) => failures.push(`page error: ${e.message}`));
page.on('console', (m) => { if (m.type() === 'error') failures.push(`console error: ${m.text()}`); });
try {
  await page.goto('http://localhost:8000/tools/depot-plan.html', { waitUntil: 'load', timeout: 60000 });
  await page.waitForFunction(() => window.planReady, null, { timeout: 30000 });
  const pageBad = await page.evaluate(() => window.planBad || []);
  for (const b of pageBad) failures.push(`page: ${b.group}: ${b.msg}`);
  console.log(`page: drawn, ${pageBad.length} problems`);
} catch (e) {
  failures.push(`page did not draw: ${e.message}`);
}
await browser.close();

if (failures.length) {
  console.error(`\nDepot plan check FAILED (${failures.length}):`);
  for (const f of failures) console.error(`  ✗ ${f}`);
  process.exit(1);
}
console.log('\nDepot plan check passed.');
