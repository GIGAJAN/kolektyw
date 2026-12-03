// Small building blocks shared by the title screen, pause menu, settings and credits,
// so the menus look the same. Colours come from the moodboard palette.
export const FONT = 'bold 15px monospace'; // the HUD font (monospace, letter-spaced)
export const COLORS = { text: '#e8dfc8', brass: '#e0b25a', copper: '#c87533', panel: '#26221b', inset: '#2f2a21', wood: '#5a4632' };

// A menu button: big, flat, brass on hover. `sub` is a small second line.
export function menuButton(label, onClick, { sub = '', primary = false } = {}) {
  const b = document.createElement('button');
  b.style.cssText = `display:block;width:300px;padding:10px 16px;cursor:pointer;text-align:center;
    color:${primary ? '#26221b' : COLORS.text};background:${primary ? COLORS.brass : 'rgba(38,34,27,.85)'};
    border:1px solid ${COLORS.wood};border-radius:3px;font:${FONT};letter-spacing:2px;text-transform:uppercase;`;
  b.textContent = label;
  if (sub) {
    const s = document.createElement('div');
    s.textContent = sub;
    s.style.cssText = 'font:12px monospace;letter-spacing:1px;text-transform:none;opacity:.75;margin-top:3px';
    b.appendChild(s);
  }
  b.addEventListener('mouseenter', () => { if (!primary) b.style.background = 'rgba(90,70,50,.95)'; });
  b.addEventListener('mouseleave', () => { if (!primary) b.style.background = 'rgba(38,34,27,.85)'; });
  // Never let a menu click fall through to the pause screen below (that one grabs the mouse).
  b.addEventListener('click', (e) => { e.stopPropagation(); onClick(e); });
  return b;
}

// A dark full-screen layer with centred content, above the game.
export function layer(z) {
  const el = document.createElement('div');
  el.style.cssText = `position:fixed;inset:0;z-index:${z};display:flex;flex-direction:column;align-items:center;
    justify-content:center;gap:10px;color:${COLORS.text};font:15px/1.5 monospace;text-align:center;user-select:none;cursor:default;`;
  el.addEventListener('click', (e) => e.stopPropagation());
  return el;
}

// A panel with a brass heading and a "Wróć" button, closed by that button or Esc.
export function modal(z, heading, fill) {
  const el = layer(z);
  el.style.background = 'rgba(10,10,8,.82)';
  const box = document.createElement('div');
  box.style.cssText = `width:min(520px,92vw);max-height:84vh;display:flex;flex-direction:column;gap:12px;padding:20px 24px;
    background:${COLORS.panel};border:1px solid ${COLORS.wood};border-radius:4px;text-align:left;`;
  const h = document.createElement('div');
  h.textContent = heading;
  h.style.cssText = `font:bold 20px monospace;letter-spacing:3px;color:${COLORS.brass};text-transform:uppercase;text-align:center`;
  const body = document.createElement('div');
  body.style.cssText = 'overflow-y:auto;display:flex;flex-direction:column;gap:12px;';
  fill(body);
  const close = () => { el.remove(); removeEventListener('keydown', onKey, true); };
  const onKey = (e) => { if (e.code === 'Escape') { e.stopPropagation(); close(); } };
  addEventListener('keydown', onKey, true);
  const back = menuButton('Wróć', close, { primary: true });
  back.style.alignSelf = 'center';
  box.append(h, body, back);
  el.appendChild(box);
  document.body.appendChild(el);
  return el;
}
