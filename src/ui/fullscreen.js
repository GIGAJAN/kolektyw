// Alt+Enter toggles fullscreen. The browser drops the mouse grab when the mode changes,
// so the pause screen appears; one click on it grabs the mouse again as usual.
export function startFullscreenKey() {
  window.addEventListener('keydown', (e) => {
    if (e.code !== 'Enter' && e.code !== 'NumpadEnter') return;
    if (!e.altKey || e.repeat) return;
    e.preventDefault();
    if (document.fullscreenElement) document.exitFullscreen?.();
    else document.documentElement.requestFullscreen?.()?.catch?.(() => {});
  });
}
