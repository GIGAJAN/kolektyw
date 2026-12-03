// Debug / cheat menu (#204), opened from the small "🛠 debug" button on the pause screen.
// For testing only: money, metals, items, gear, time, weather, jumping to places, heat, saving.
// main.js hands it the views and the places once: setDebugContext({ views, places }).
import { modal, menuButton, COLORS } from './menuKit.js';
import { state, saveGame, addItem, addMetal } from '../state.js';
import { METALS } from '../data/metals.js';
import { ITEMS } from '../data/items.js';
import { TOOLS } from '../data/tools.js';
import { VEHICLES } from '../data/vehicles.js';
import { WEATHER } from '../data/time.js';
import { now, clockText, advanceMinutes, minutesUntil, setClockSpeed, getClockSpeed } from '../world/clock.js';
import { moonName } from '../world/calendar.js';
import { setWeatherOverride, getWeatherOverride } from '../world/weather.js';
import { refillBattery } from '../raid/raidTimer.js';
import { ACOUSTICS_DEBUG, toggleAcousticsDebug } from '../audio/acoustics/debugView.js';

let ctx = { views: null, places: {} };
export function setDebugContext({ views, places }) { ctx = { views, places: places ?? {} }; }

const GEAR = ['headlamp', 'filter_red', 'filter_cold']; // flashlight gear kept in state.tools
const KIND_PL = { clear: 'pogodnie', cloudy: 'zachmurzenie', overcast: 'pochmurno', drizzle: 'mżawka', rain: 'deszcz', fog: 'mgła' };

// A small button for a row of chips.
function chip(label, onClick) {
  const b = menuButton(label, onClick);
  b.style.width = 'auto';
  b.style.padding = '5px 9px';
  b.style.font = '12px monospace';
  b.style.letterSpacing = '0';
  b.style.textTransform = 'none';
  return b;
}

function section(body, title) {
  const h = document.createElement('div');
  h.textContent = title;
  h.style.cssText = `font:bold 13px monospace;letter-spacing:2px;color:${COLORS.copper};text-transform:uppercase;`;
  const row = document.createElement('div');
  row.style.cssText = 'display:flex;flex-wrap:wrap;gap:6px;';
  body.append(h, row);
  return row;
}

// "dzień 3, 21:07, 15 października 1997, pełnia, deszcz 6°C"
function timeText() {
  const n = now();
  const w = n.weather;
  return `dzień ${n.day}, ${clockText(n.minutes)}, ${n.date.text}, ${moonName(n.moon)}, ${w.snow ? 'śnieg' : KIND_PL[w.kind]} ${Math.round(w.temp)}°C`;
}

export function openDebugMenu() {
  modal(20, '🛠 Debug', (body) => {
    const note = document.createElement('div');
    note.style.cssText = 'font-size:12px;opacity:.8;min-height:18px;';
    const say = (t) => { note.textContent = t; };
    // Run a cheat that changes the save: do it, save, tell what happened.
    const cheat = (msg, fn) => () => { fn(); saveGame(); say(msg); };

    const time = document.createElement('div');
    time.style.cssText = `font-size:13px;color:${COLORS.brass};`;
    const refresh = () => { time.textContent = timeText(); };
    refresh();
    const skip = (m) => { advanceMinutes(m); refresh(); say('Czas przesunięty (zapisano).'); };

    let row = section(body, 'Pieniądze');
    for (const n of [1000, 10000]) row.append(chip(`+${n.toLocaleString('pl-PL')} rub.`, cheat(`+${n} rub.`, () => { state.money += n; })));

    row = section(body, 'Metale');
    row.append(chip('+50 kg każdego', cheat('Dodano metale.', () => { for (const id of Object.keys(METALS)) addMetal(id, 50); })));

    row = section(body, 'Przedmioty');
    row.append(chip('+5 każdego', cheat('Dodano przedmioty.', () => { for (const id of Object.keys(ITEMS)) addItem(id, 5); })));

    row = section(body, 'Sprzęt');
    const give = (id) => { if (!state.tools.includes(id)) state.tools.push(id); };
    row.append(chip('Wszystkie narzędzia', cheat('Masz wszystkie narzędzia.', () => Object.keys(TOOLS).forEach(give))));
    row.append(chip('Czołówka i filtry', cheat('Masz czołówkę i filtry.', () => GEAR.forEach(give))));
    for (const [id, v] of Object.entries(VEHICLES)) {
      row.append(chip(`${v.icon} ${v.name}`, cheat(`Pojazd: ${v.name}.`, () => { state.vehicle = id; })));
    }

    row = section(body, 'Czas');
    body.insertBefore(time, row);
    row.append(chip('+1 h', () => skip(60)), chip('+6 h', () => skip(360)));
    row.append(chip('do 22:00 (noc)', () => skip(minutesUntil(22 * 60))));
    row.append(chip('do 07:00 (rano)', () => skip(minutesUntil(7 * 60))));
    const speedBtns = [1, 10, 60].map((k) => {
      const b = chip(`x${k}`, () => { setClockSpeed(k); paintSpeed(); say(`Zegar x${k} (tylko ta sesja).`); });
      b.dataset.k = k;
      return b;
    });
    const paintSpeed = () => speedBtns.forEach((b) => { b.style.borderColor = +b.dataset.k === getClockSpeed() ? COLORS.brass : COLORS.wood; });
    paintSpeed();
    const label = document.createElement('span');
    label.textContent = 'prędkość:';
    label.style.cssText = 'align-self:center;font-size:12px;opacity:.8;margin-left:8px;';
    row.append(label, ...speedBtns);

    row = section(body, 'Pogoda');
    let snow = !!getWeatherOverride()?.snow;
    const snowBtn = chip('', () => {
      snow = !snow;
      paintSnow();
      const o = getWeatherOverride();
      if (o) { setWeatherOverride(o.kind, { snow }); refresh(); }
    });
    const paintSnow = () => { snowBtn.textContent = `śnieg: ${snow ? 'tak' : 'nie'}`; };
    paintSnow();
    row.append(chip('auto', () => { setWeatherOverride(null); refresh(); say('Pogoda: automatyczna.'); }));
    for (const kind of WEATHER.kinds) {
      row.append(chip(KIND_PL[kind], () => { setWeatherOverride(kind, { snow }); refresh(); say(`Pogoda wymuszona: ${KIND_PL[kind]}.`); }));
    }
    row.append(snowBtn);

    row = section(body, 'Miejsca');
    for (const id of Object.keys(ctx.places)) {
      row.append(chip(id, () => { ctx.views?.goTo(id); say(`Idziemy: ${id}.`); }));
    }

    row = section(body, 'Inne');
    row.append(chip('Heat na 0', cheat('Heat = 0.', () => { state.heat = 0; })));
    row.append(chip(`Debug akustyki: ${ACOUSTICS_DEBUG ? 'wyłącz' : 'włącz'} (przeładuje stronę)`, () => { saveGame(); toggleAcousticsDebug(); }));
    const batt = chip('Naładuj baterię', () => say(refillBattery() ? 'Bateria latarki: 100%.' : 'Tylko podczas wyprawy.'));
    const onRaid = !!ctx.places[ctx.views?.active]?.onSwitch; // only raid places have it
    if (!onRaid) { batt.disabled = true; batt.style.opacity = '.4'; }
    row.append(batt);
    if (!onRaid) { const n = document.createElement('span'); n.textContent = '(bateria: tylko podczas wyprawy)'; n.style.cssText = 'align-self:center;font-size:12px;opacity:.7;'; row.append(n); }
    row.append(chip('Zapisz grę', () => say(saveGame() ? 'Zapisano.' : 'Nie udało się zapisać.')));
    body.append(note);
  });
}
