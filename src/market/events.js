// Market news events: every new day there is a chance that something happens
// (a strike, a crackdown, a rumour…) that pushes prices for a few days and
// then fades. The radio in the cellar announces them (radio.js).
// What is running lives in the save game as state.news:
//   { active: [{ id, left, days, real }], today: { kind: 'event'|'flavour'|'quiet', id } | null }
// "left" counts down each day; "real: false" is a rumour that turned out wrong
// (it is announced, but moves no prices).
import { METALS } from '../data/metals.js';
import { NEWS, EVENTS, FLAVOUR, QUIET } from '../data/news.js';
import { state } from '../state.js';
import { pickFlavourId } from './flavour.js';

const eventById = (id) => EVENTS.find((e) => e.id === id);
const flavourById = (id) => FLAVOUR.find((f) => f.id === id);
const rand = (a, b) => a + Math.floor(Math.random() * (b - a + 1));

// Metal ids a key of "effects" stands for (a metal id itself, or a group like "copper").
function metalsOf(key) {
  const group = NEWS.groups[key];
  if (!group) return METALS[key] ? [key] : [];
  return group.metals ?? Object.keys(METALS);
}
const labelOf = (key) => NEWS.groups[key]?.label ?? METALS[key]?.name ?? key;

// How strong an event is today: full on its first day, fading to nothing.
const strength = (a) => a.left / a.days;

// Price multiplier from all running (real) events for one metal, e.g. 1.3 = +30%.
export function eventMultiplier(metalId) {
  let m = 1;
  for (const a of state.news.active) {
    const ev = eventById(a.id);
    if (!ev || !a.real) continue;
    for (const [key, pct] of Object.entries(ev.effects)) {
      if (metalsOf(key).includes(metalId)) m *= 1 + (pct / 100) * strength(a);
    }
  }
  return m;
}

// For the price board: running real events that touch this metal, with their push in %.
export function eventsAffecting(metalId) {
  const out = [];
  for (const a of state.news.active) {
    const ev = eventById(a.id);
    if (!ev || !a.real) continue;
    for (const [key, pct] of Object.entries(ev.effects)) {
      if (metalsOf(key).includes(metalId)) out.push({ headline: ev.headline, pct, left: a.left });
    }
  }
  return out;
}

// Call once per new day, BEFORE the prices step: ages the events, maybe starts one,
// and picks today's bulletin.
export function rollNewsDay() {
  const news = state.news;
  for (const a of news.active) a.left -= 1;
  news.active = news.active.filter((a) => a.left > 0);

  let started = null;
  if (news.active.length < NEWS.maxActive && Math.random() < NEWS.chancePerDay) {
    const pool = EVENTS.filter((e) => !news.active.some((a) => a.id === e.id));
    const total = pool.reduce((s, e) => s + e.weight, 0);
    let roll = Math.random() * total;
    started = pool.find((e) => (roll -= e.weight) < 0) ?? pool[pool.length - 1] ?? null;
  }
  if (started) {
    const days = rand(...started.days);
    const real = started.truth === undefined || Math.random() < started.truth;
    news.active.push({ id: started.id, left: days, days, real });
    news.today = { kind: 'event', id: started.id };
  } else if (Math.random() < NEWS.flavourChance) {
    news.today = { kind: 'flavour', id: pickFlavourId() };
  } else {
    news.today = { kind: 'quiet', id: 'quiet' };
  }
}

const daysText = (n) => `${n} ${n === 1 ? 'dzień' : 'dni'}`;

// "Miedź ↑ (+30%) przez 3 dni" — what the headline would mean for prices.
function meaning(ev, left) {
  const parts = Object.entries(ev.effects).map(([key, pct]) => `${labelOf(key)} ${pct > 0 ? '↑' : '↓'} (${pct > 0 ? '+' : ''}${pct}%)`);
  return `${parts.join(', ')} przez ${daysText(left)}`;
}

// Today's radio bulletin: the main item first, then events that are still running.
// Each item: { headline, detail, meaning (or ''), note ('' | 'plotka'…) }.
export function todaysBulletin() {
  const items = [];
  const today = state.news.today;
  const first = today?.kind === 'event' ? eventById(today.id)
    : today?.kind === 'flavour' ? flavourById(today.id) : null;
  const main = first ?? QUIET;
  const activeToday = today?.kind === 'event' ? state.news.active.find((a) => a.id === today.id) : null;
  items.push(describe(main, activeToday, true));
  for (const a of state.news.active) {
    if (a === activeToday) continue;
    const ev = eventById(a.id);
    if (ev) items.push(describe(ev, a, false));
  }
  return items;
}

function describe(src, active, isNew) {
  const rumour = src.truth !== undefined;
  return {
    headline: (isNew ? '' : 'Wciąż aktualne: ') + src.headline,
    detail: src.detail,
    meaning: active && src.effects ? meaning(src, active.left) : '',
    note: rumour ? 'Plotka, nie wszystko musi być prawdą.' : '',
  };
}
