// A small HUD for building dangers: a noise meter (same look as the depot's)
// and a warning line. Built from JavaScript; hidden unless a hazard shows it.
export function createHazardHud() {
  const root = document.createElement('div');
  root.style.display = 'none';
  root.innerHTML = `
    <div data-box style="position:fixed;top:100px;left:16px;pointer-events:none;font:13px/1.4 monospace;color:#c9c2b0;text-shadow:0 0 6px #000;display:none">
      <div>HAŁAS</div>
      <div style="width:150px;height:6px;background:#2b2e27;margin-top:5px;border:1px solid #4a4a40">
        <div data-bar style="height:100%;width:0%;background:#c0603f;transition:width .2s"></div>
      </div>
    </div>
    <div data-dose style="position:fixed;top:140px;left:16px;pointer-events:none;font:13px/1.4 monospace;color:#c9c2b0;text-shadow:0 0 6px #000;display:none">
      <div>DAWKA</div>
      <div style="width:150px;height:6px;background:#2b2e27;margin-top:5px;border:1px solid #4a4a40">
        <div data-dosebar style="height:100%;width:0%;background:#9fdc7a;transition:width .2s"></div>
      </div>
    </div>
    <div data-flash style="position:fixed;inset:0;pointer-events:none;background:#ffe3a8;opacity:0;transition:opacity .5s"></div>
    <div data-warn style="position:fixed;bottom:92px;left:50%;transform:translateX(-50%);max-width:min(620px,90vw);text-align:center;pointer-events:none;font:bold 15px/1.4 monospace;color:#ffd9c0;text-shadow:0 0 8px #000;display:none"></div>`;
  document.body.appendChild(root);
  const box = root.querySelector('[data-box]');
  const bar = root.querySelector('[data-bar]');
  const warn = root.querySelector('[data-warn]');
  const doseBox = root.querySelector('[data-dose]');
  const doseBar = root.querySelector('[data-dosebar]');
  const flashEl = root.querySelector('[data-flash]');
  let warnTimer = 0;

  return {
    // meter: null hides the noise meter, otherwise 0..1
    noise(meter) {
      root.style.display = 'block';
      box.style.display = meter === null ? 'none' : 'block';
      if (meter !== null) bar.style.width = `${Math.round(meter * 100)}%`;
    },
    // Radiation dose (radar base): null hides it, otherwise 0..1. Green, then the usual warning red.
    dose(meter) {
      root.style.display = 'block';
      doseBox.style.display = meter === null ? 'none' : 'block';
      if (meter !== null) {
        doseBar.style.width = `${Math.round(meter * 100)}%`;
        doseBar.style.background = meter > 0.55 ? '#c0603f' : '#9fdc7a';
      }
    },
    // A short bright flash (a mine going off).
    flash() {
      root.style.display = 'block';
      flashEl.style.transition = 'none';
      flashEl.style.opacity = '0.9';
      requestAnimationFrame(() => { flashEl.style.transition = 'opacity .5s'; flashEl.style.opacity = '0'; });
    },
    // A line of text; ms = 0 keeps it up until say('') is called.
    say(text, ms = 3000) {
      root.style.display = 'block';
      clearTimeout(warnTimer);
      warn.textContent = text;
      warn.style.display = text ? 'block' : 'none';
      if (text && ms) warnTimer = setTimeout(() => (warn.style.display = 'none'), ms);
    },
    hide() {
      clearTimeout(warnTimer);
      warn.style.display = 'none';
      box.style.display = 'none';
      doseBox.style.display = 'none';
      root.style.display = 'none';
    },
  };
}
