// Smoke check: open the game in headless Chromium and report any errors.
// Expects the game to be served at http://localhost:8000/ (see smoke.yml).
// Run: node tests/smoke.mjs   (needs `playwright` installed, not committed)
import { chromium } from 'playwright';
import { mkdirSync } from 'node:fs';

const BASE = 'http://localhost:8000';
const SHOTS = new URL('./screenshots/', import.meta.url).pathname;
mkdirSync(SHOTS, { recursive: true });

// Noise we deliberately ignore (not game bugs):
//  - favicon.ico 404 (the game has no favicon; the browser asks anyway)
//  - generic "Failed to load resource ... 404" lines for favicon only
//  - api.github.com: the version badge (src/ui/versionBadge.js) asks GitHub for
//    the latest commit; on GitHub's machines that is sometimes refused (403,
//    rate limit). The badge is optional and the game does not depend on it.
const IGNORED = [/favicon/i, /api\.github\.com/i];

const problems = []; // { scenario, text }
const wait = (ms) => new Promise((r) => setTimeout(r, ms));

const browser = await chromium.launch({
  headless: true,
  // Software rendering so WebGL works on a machine without a GPU.
  args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
});

// Opens a fresh page that records errors under the given scenario name.
// `sink` lets a scenario collect its errors apart from the rest (the depot does).
async function openPage(scenario, path, sink = problems) {
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
  const record = (text) => {
    if (IGNORED.some((re) => re.test(text))) return;
    sink.push({ scenario, text });
  };
  page.on('console', (m) => {
    if (m.type() === 'error') record(`console error: ${m.text()} ${m.location().url || ''}`.trim());
  });
  page.on('pageerror', (e) => record(`uncaught error: ${e.message}`));
  page.on('requestfailed', (r) => record(`request failed: ${r.url()} (${r.failure()?.errorText})`));
  // 90 s: with pages loading side by side, one can take longer than the default 30 s.
  await page.goto(`${BASE}${path}`, { waitUntil: 'load', timeout: 90000 }).catch((e) => record(`could not open ${path}: ${e.message}`));
  return page;
}

async function checkCanvas(scenario, page, sink = problems) {
  const hasCanvas = await page.evaluate(() => !!document.querySelector('canvas')).catch(() => false);
  if (!hasCanvas) sink.push({ scenario, text: 'no <canvas> on the page (WebGL did not start)' });
}

// Hides the pause screen and the other overlays for a clean picture.
// The game re-shows the pause screen every 500 ms (playerControls.js sets its
// inline display), so a plain inline `display:none` is undone before the shot.
// A stylesheet rule with !important wins over that inline style.
async function hideOverlays(page) {
  await page.evaluate(() => {
    const style = document.createElement('style');
    style.textContent = '[data-smoke-hide]{display:none !important}';
    document.head.appendChild(style);
    for (const el of document.querySelectorAll('body > div')) {
      if (/KLIKNIJ|podgl¹d lokalny|wersja:/.test(el.textContent)) el.dataset.smokeHide = '';
    }
    for (const sel of ['#hint', '#switch-view']) document.querySelector(sel)?.setAttribute('data-smoke-hide', '');
  }).catch(() => {});
  await wait(300);
}

// Clean shots for the README: the same view, without the pause screen (and the
// title screen, which the ?debug starts skip), the version badge, the controls
// hint and the debug button. The in-game HUD (bag, money, clock) stays, because it is part of the game.
async function readmeShot(page, name) {
  await hideOverlays(page);
  await page.screenshot({ path: `${SHOTS}readme-${name}.png` });
}

// Each job opens its own page, so independent jobs can run side by side.
// The fixed waits are what made the check slow (~4 min one after another).
const jobs = [];

// Scenario 1: raid view, the boiler house, then the cellar view via the switch button.
jobs.push(async () => {
  const s = 'start page';
  const page = await openPage(s, '/');
  await wait(6000);
  await checkCanvas(s, page);
  await page.screenshot({ path: `${SHOTS}raid.png` });
  await page.close();
});

// The title screen now covers `/`, so the README shot of the boiler house starts in it directly.
jobs.push(async () => {
  const page = await openPage('start page (boiler house)', '/?debug&scene=building');
  await wait(4000);
  await readmeShot(page, 'boiler-house');
  await page.close();
});

// The skip button is a debug tool (only visible with ?debug since #69),
// so reach the cellar through /?debug. Before #69, ?debug is simply ignored.
jobs.push(async () => {
  const s = 'start page';
  const page = await openPage(s + ' (?debug)', '/?debug');
  await wait(4000);
  const btn = await page.$('#switch-view:visible');
  if (btn) {
    await btn.click();
    await wait(3000);
    await page.screenshot({ path: `${SHOTS}cellar.png` });
    await readmeShot(page, 'cellar');
  } else {
    problems.push({ scenario: s, text: 'button #switch-view not visible on /?debug' });
  }
  await page.close();
});

// Scenario 2: depot. Depending on whether the debug switch exists yet, one
// of the two URLs is the way in; at least one must load cleanly.
jobs.push(async () => {
  const variants = ['/?scene=depot', '/?debug&scene=depot'];
  const results = [];
  for (const [i, path] of variants.entries()) {
    const s = `depot ${path}`;
    const errors = [];
    const page = await openPage(s, path, errors);
    await wait(8000);
    await checkCanvas(s, page, errors);
    await page.screenshot({ path: `${SHOTS}${i === 0 ? 'depot' : 'depot-debug'}.png` });
    if (path.includes('debug')) await readmeShot(page, 'depot');
    await page.close();
    results.push({ path, errors });
  }
  if (results.some((r) => r.errors.length === 0)) {
    console.log('Depot opened cleanly via: ' + results.filter((r) => !r.errors.length).map((r) => r.path).join(', '));
  } else {
    for (const r of results) problems.push(...r.errors);
  }
});

// Scenario 3: generated buildings (#20). Fixed seeds, so the screenshots are
// comparable from run to run. Any error while building one fails the check.
for (const [scene, seed] of [['kolkhoz', 1], ['kolkhoz', 7], ['panelBlock', 1], ['phoneExchange', 1], ['radarBase', 1]]) {
  jobs.push(async () => {
    const s = `${scene} seed ${seed}`;
    const page = await openPage(s, `/?debug&scene=${scene}&seed=${seed}`);
    await wait(6000);
    await checkCanvas(s, page);
    await page.screenshot({ path: `${SHOTS}${scene}-${seed}.png` });
    if (scene === 'kolkhoz' && seed === 1) await readmeShot(page, 'kolkhoz');
    await page.close();
  });
}

// Scenario 4: the courtyard with the space elevator build site (#88): the bare site, the finished
// tower with the capsule, and the ending (started by itself with &ending=SECONDS: 14 = mid-ride
// above the town, 26 = the credits). Any error while building or running them fails the check.
for (const [name, path, shot] of [
  ['courtyard stage 0', '/?debug&scene=courtyard&elevator=0', 'courtyard-0'],
  ['courtyard', '/?debug&scene=courtyard&elevator=6', 'courtyard'],
  ['courtyard ending ride', '/?debug&scene=courtyard&elevator=6&ending=14', 'courtyard-ride'],
  ['courtyard credits', '/?debug&scene=courtyard&elevator=6&ending=26', 'courtyard-credits'],
]) {
  jobs.push(async () => {
    const page = await openPage(name, path);
    await wait(name === 'courtyard' || name === 'courtyard stage 0' ? 6000 : 12000);
    await checkCanvas(name, page);
    // The ending plays under the pause screen; hide it so the ride itself shows.
    if (path.includes('ending')) await hideOverlays(page);
    await page.screenshot({ path: `${SHOTS}${shot}.png` });
    if (shot === 'courtyard') await readmeShot(page, 'courtyard');
    await page.close();
  });
}

// Run the jobs two at a time. Three at once made a page time out (#276); too many and the software-rendered
// WebGL starves the CPU; SMOKE_PARALLEL=1 gives the old one-by-one run.
const PARALLEL = Math.max(1, Number(process.env.SMOKE_PARALLEL) || 2);
const queue = [...jobs];
await Promise.all(Array.from({ length: PARALLEL }, async () => {
  while (queue.length) await queue.shift()();
}));

await browser.close();

// Any WebGL-creation failure is reported by the game as a console error,
// so it is already in `problems`; make it stand out in the summary.
if (problems.length) {
  console.log(`\nFAILED: ${problems.length} problem(s) found in the game:\n`);
  for (const p of problems) {
    const webgl = /Error creating WebGL context/i.test(p.text) ? ' [WEBGL]' : '';
    console.log(` - [${p.scenario}]${webgl} ${p.text}`);
  }
  console.log('\nSee the "screenshots" artifact of this run to look at the game.');
  process.exit(1);
}
console.log('OK: the game loaded without errors in all scenarios.');
