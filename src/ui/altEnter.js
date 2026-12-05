// Alt+Enter toggles fullscreen. The browser drops the mouse grab when the mode changes, so we
// take it back right after (Alt+Enter is a key press, so the browser allows it). If it still
// refuses, a small "kliknij, aby grać dalej" hint shows instead of the pause screen.
import { noteSoftExit, regrab } from './uiLock.js';

let wasGrabbed = false;

export function startFullscreenKey() {
  document.addEventListener('fullscreenchange', () => {
    if (!wasGrabbed) return; // you were paused or in a panel: nothing to give back
    wasGrabbed = false;
    if (!document.pointerLockElement) regrab();
  });
  window.addEventListener('keydown', (e) => {
    if (e.code !== 'Enter' && e.code !== 'NumpadEnter') return;
    if (!e.altKey || e.repeat) return;
    e.preventDefault();
    wasGrabbed = !!document.pointerLockElement;
    if (wasGrabbed) noteSoftExit(); // the browser is about to drop the grab by itself: not a pause
    if (document.fullscreenElement) document.exitFullscreen?.();
    else document.documentElement.requestFullscreen?.()?.catch?.(() => {});
  });
}
