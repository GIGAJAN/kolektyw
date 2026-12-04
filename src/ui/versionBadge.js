// Small label in the bottom-right corner that says which version of the game
// is on GitHub, and warns if this browser is still running old remembered files.
//
// Why: GitHub Pages tells browsers to keep each file for up to 10 minutes, so
// right after a merge you can get a mix of old and new files and things seem
// broken. This needs no upkeep: the version comes from the latest commit on
// main, and the check compares the files this page loaded with fresh copies.
const REPO = 'GIGAJAN/kolektyw';

const badge = document.createElement('div');
badge.style.cssText = `
  position: fixed; right: 12px; bottom: 30px; z-index: 10; /* above the controls hint line (it runs the whole width) */
  color: #8a857a; font: 12px/1.3 monospace; text-align: right; pointer-events: none;`;
document.body.appendChild(badge);

const isLocal = location.protocol === 'file:' || ['localhost', '127.0.0.1'].includes(location.hostname);
let versionText = isLocal ? 'podgląd lokalny' : 'wersja: …';
let warning = '';

function render() {
  badge.innerHTML = '';
  if (warning) {
    const w = document.createElement('div');
    w.textContent = warning;
    w.style.cssText = 'color:#ffb35c;font-weight:bold;';
    badge.appendChild(w);
  }
  const v = document.createElement('div');
  v.textContent = versionText;
  badge.appendChild(v);
}

// The newest change on GitHub, e.g. "wersja: 2 gru, 19:40 · PR #49".
async function showLatestVersion() {
  try {
    const res = await fetch(`https://api.github.com/repos/${REPO}/commits/main`);
    if (!res.ok) throw new Error(res.status);
    const commit = await res.json();
    const when = new Date(commit.commit.committer.date).toLocaleString('pl-PL', {
      day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit',
    });
    const pr = commit.commit.message.match(/#(\d+)/)?.[1];
    const latest = `${when} · ${pr ? `PR #${pr}` : commit.sha.slice(0, 7)}`;
    versionText = isLocal ? `podgląd lokalny · na GitHubie: ${latest}` : `wersja: ${latest}`;
  } catch {
    if (!isLocal) versionText = ''; // offline or too many checks: just hide it
  }
  render();
}

// Compare every game file this page loaded with a fresh copy from the server.
// Skipped on your own computer: local files change while you work, which isn't a problem.
async function warnIfOldFiles() {
  if (isLocal) return;
  const urls = new Set([location.origin + location.pathname]);
  for (const entry of performance.getEntriesByType('resource')) {
    const url = new URL(entry.name);
    if (url.origin === location.origin && url.pathname.endsWith('.js')) urls.add(url.origin + url.pathname);
  }
  const read = (url, cache) => fetch(url, { cache }).then((r) => r.text());
  try {
    const results = await Promise.all([...urls].map(async (url) => {
      const [remembered, fresh] = await Promise.all([read(url, 'force-cache'), read(url, 'no-store')]);
      return remembered !== fresh;
    }));
    if (results.some(Boolean)) warning = '⚠ Stara wersja w pamięci przeglądarki: wciśnij Ctrl+F5';
  } catch {
    // Offline: nothing to compare with.
  }
  render();
}

render();
showLatestVersion();
// Wait until the game has loaded all its files before checking them.
window.addEventListener('load', () => setTimeout(warnIfOldFiles, 1500));
