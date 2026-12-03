// Playing with friends: the screen (pause menu → "Gra ze znajomymi") and a
// small badge at the top of the view while you're in a room.
import { modal, menuButton, COLORS } from '../ui/menuKit.js';
import { NET, PLAYER_COLOURS } from '../data/net.js';
import {
  hostRoom, joinRoom, leaveRoom, isOnline, roomCode, myRole, mySlotNo, playerName,
  friendList, onNetChange, onNetAlert,
} from './net.js';

export function openLobby() {
  let unsubscribe = () => {};
  const el = modal(40, 'Gra ze znajomymi', (body) => {
    const render = () => {
      if (!el?.isConnected && el) { unsubscribe(); return; } // the screen was closed
      body.innerHTML = '';
      if (isOnline()) renderRoom(body);
      else renderStart(body);
    };
    unsubscribe = onNetChange(render);
    queueMicrotask(render);
  });
}

function renderStart(body) {
  const note = text(`Do ${NET.maxPlayers} osób. Wspólna piwnica: gracie na zapisie gospodarza, ze wspólnym magazynem, ` +
    'pieniędzmi, ulepszeniami i windą. Twój własny zapis czeka nietknięty, aż wyjdziesz z pokoju. ' +
    'Widzicie się w tym samym miejscu, w losowych budynkach dostajecie ten sam budynek, ' +
    'a kabel podniesiony przez jedną osobę znika u pozostałych.', 'opacity:.8;font-size:13px');
  const name = input(playerName(), 'Twoje imię', 16);
  const code = input('', 'KOD', NET.codeLength);
  code.style.textTransform = 'uppercase';
  code.style.letterSpacing = '6px';
  code.style.width = '120px';
  const status = text('', 'min-height:20px');

  const busy = (msg) => { status.style.color = COLORS.text; status.textContent = msg; };
  const fail = (e) => { status.style.color = '#ff8a3c'; status.textContent = e.message || String(e); };

  const host = menuButton('Załóż pokój', async () => {
    busy('Zakładam pokój…');
    try { await hostRoom(name.value); } catch (e) { fail(e); }
  }, { primary: true, sub: 'dostaniesz kod dla znajomych' });
  const join = menuButton('Dołącz', async () => {
    busy('Łączę…');
    try { await joinRoom(code.value, name.value); } catch (e) { fail(e); }
  });
  host.style.width = join.style.width = '100%';

  const joinRow = document.createElement('div');
  joinRow.style.cssText = 'display:flex;gap:10px;align-items:center';
  joinRow.append(code, join);
  body.append(note, label('Imię'), name, host, label('Albo wpisz kod pokoju znajomego'), joinRow, status);
}

function renderRoom(body) {
  const c = document.createElement('div');
  c.textContent = roomCode();
  c.style.cssText = `font:bold 40px monospace;letter-spacing:12px;color:${COLORS.brass};text-align:center`;
  const hint = text(myRole() === 'host'
    ? 'Podaj ten kod znajomym. Oni wybierają „Dołącz” i go wpisują. Twoja piwnica jest teraz wspólna.'
    : 'Jesteś w pokoju znajomego: gracie w jego piwnicy. Po rozłączeniu wrócisz do swojej.', 'text-align:center;opacity:.8');
  const list = document.createElement('div');
  list.style.cssText = `padding:8px 10px;background:${COLORS.inset};border:1px solid ${COLORS.wood};line-height:1.8`;
  const row = (name, slot, extra) => {
    const r = document.createElement('div');
    const dot = document.createElement('span');
    dot.textContent = '● ';
    dot.style.color = (PLAYER_COLOURS[slot] ?? PLAYER_COLOURS[0]).name;
    const n = document.createElement('span');
    n.textContent = name; // someone else's text: never as HTML
    const e = document.createElement('span');
    e.textContent = extra;
    e.style.opacity = '.6';
    r.append(dot, n, e);
    return r;
  };
  list.append(row(playerName(), mySlotNo(), ' (ty)'));
  for (const f of friendList()) list.append(row(f.name, f.slot, f.place ? ` · ${PLACE_NAMES[f.place] ?? f.place}` : ''));
  if (friendList().length === 0) list.append(text('Czekam na znajomych…', 'opacity:.6'));
  const leave = menuButton('Rozłącz', () => leaveRoom());
  leave.style.width = '100%';
  body.append(c, hint, list, leave);
}

const PLACE_NAMES = {
  cellar: 'w piwnicy', courtyard: 'na podwórku', building: 'w kotłowni', depot: 'w zajezdni',
  kolkhoz: 'w kołchozie', panelBlock: 'w bloku', phoneExchange: 'w centrali', radarBase: 'w bazie radarowej',
};

function input(value, placeholder, max) {
  const i = document.createElement('input');
  i.value = value;
  i.placeholder = placeholder;
  i.maxLength = max;
  i.style.cssText = `padding:8px 10px;background:${COLORS.inset};color:${COLORS.text};border:1px solid ${COLORS.wood};
    border-radius:3px;font:bold 15px monospace;outline:none;width:100%;box-sizing:border-box`;
  // Typing must not reach the game (M would mute the sound, N the music...).
  for (const type of ['keydown', 'keyup']) i.addEventListener(type, (e) => { if (e.code !== 'Escape') e.stopPropagation(); });
  return i;
}
const label = (t) => text(t, `color:${COLORS.brass};letter-spacing:1px;font-size:13px;margin-bottom:-6px`);
function text(t, css = '') {
  const d = document.createElement('div');
  d.textContent = t;
  d.style.cssText = css;
  return d;
}

// The badge at the top of the view: "👥 KXQP · Ola, Bartek". Also shows short alerts.
export function createNetBadge() {
  const el = document.createElement('div');
  el.style.cssText = `position:fixed;top:10px;left:50%;transform:translateX(-50%);z-index:11;display:none;pointer-events:none;
    padding:3px 10px;background:rgba(38,34,27,.75);border:1px solid ${COLORS.wood};border-radius:3px;
    color:${COLORS.text};font:bold 13px monospace;text-shadow:0 0 6px #000;white-space:nowrap`;
  document.body.appendChild(el);
  let alert = '', alertUntil = 0;
  const render = () => {
    const now = performance.now();
    if (isOnline()) {
      const names = friendList().map((f) => f.name).join(', ');
      el.textContent = `👥 ${roomCode()} · 🏠 wspólna piwnica · ${names || 'czekam na znajomych'}`;
      el.style.display = 'block';
    } else if (now < alertUntil) {
      el.textContent = alert;
      el.style.display = 'block';
    } else {
      el.style.display = 'none';
    }
  };
  onNetChange(render);
  onNetAlert((t) => { alert = `👥 ${t}`; alertUntil = performance.now() + 5000; render(); setTimeout(render, 5100); });
  setInterval(render, 1000);
}
