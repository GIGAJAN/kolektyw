// One place that decides who owns the mouse: the game (grabbed, looking around) or a panel
// (inventory, shop, phone, minigame...). Every panel calls openPanel(name) when it opens and
// closePanel(name) when it closes. While any panel is open the pause screen stays hidden (the
// panel has the mouse). When the last one closes the game grabs the mouse again right away
// (closing is a click or a key press, so the browser allows it); if the browser refuses, a small
// "kliknij, aby grać dalej" hint shows instead of the pause screen. See src/raid/playerControls.js.
const open = new Set();
let onChange = () => {};
let grab = () => {};
let lastExit = 0;     // when the mouse was last released, by anything (Esc, panel, fullscreen)
let softExitAt = -1e9; // when something other than the player released it (fullscreen toggle)

// playerControls plugs itself in here: change() = the set of open panels changed,
// regrab() = try to take the mouse back without showing the pause screen.
export function connectUiLock({ change, regrab }) { onChange = change; grab = regrab; }

export const isPanelOpen = () => open.size > 0;
export const msSinceExit = () => performance.now() - lastExit;

// Same name twice is harmless (a panel that is already open stays one panel).
export function openPanel(name) {
  const wasEmpty = open.size === 0;
  open.add(name);
  if (wasEmpty) { lastExit = performance.now(); try { document.exitPointerLock?.(); } catch { /* not locked */ } }
  onChange();
}

// Closing a panel that is not open does nothing, so close() can be called from reset() safely.
export function closePanel(name) {
  if (!open.delete(name)) return;
  onChange();
  if (open.size === 0) grab();
}

// The mouse was released (playerControls tells us on every unlock): the browser refuses to grab it again for ~1 s.
export function noteExit() { lastExit = performance.now(); }
// Fullscreen is about to drop the mouse grab by itself: that is not a pause.
export function noteSoftExit() { softExitAt = performance.now(); }
export const softExitRecent = () => performance.now() - softExitAt < 1500;
export function regrab() { if (open.size === 0) grab(); }
