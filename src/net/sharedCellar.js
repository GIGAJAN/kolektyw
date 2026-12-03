// Playing with friends: one shared cellar, the hub of the room.
// The HOST's save is the shared world: storage, metal, money, upgrades, tools,
// the elevator. A friend who joins gets a copy of it (their own save is left
// alone and comes back when they leave the room).
//
// Every quarter of a second each friend works out what THEY changed since the
// last copy and sends only that to the host, as small "operations":
//   add  money, Heat, fuel, reputation, metal kg, stored items, elevator donations
//        (adding, so two people burning cable at once never overwrite each other)
//   max  upgrade levels, the elevator stage, the day (they only ever go up)
//   tools  the tools anyone has bought
//   set  everything else (prices, orders, radio news, the lab notebook, the vehicle)
// The host applies them to its state and sends the whole new state to everyone.
import { state, replaceState, setSavingEnabled, saveGame, loadGame, resetState } from '../state.js';
import { myRole, send, onMessage, onFriendJoined, onRoleChange } from './net.js';

const ADD = ['money', 'heat', 'fuel', 'reputation'];
const ADD_MAPS = ['metals', 'inventory', 'donated'];         // id -> amount
const SET = ['vehicle', 'prices', 'priceHistory', 'orders', 'news', 'chemNotes', 'lightFilter'];

const clone = (o) => JSON.parse(JSON.stringify(o));

// A flat view of the state that's easy to compare.
function view(s) {
  const inventory = {};
  for (const e of s.inventory) inventory[e.item] = (inventory[e.item] ?? 0) + e.count;
  return { s, inventory, metals: s.metals, donated: s.elevator.donated };
}

// What changed from `base` to `cur`, as operations.
function diff(cur, base) {
  const a = view(cur), b = view(base), ops = [];
  for (const k of ADD) if (cur[k] !== base[k]) ops.push({ op: 'add', k, d: cur[k] - base[k] });
  for (const m of ADD_MAPS) {
    for (const id of new Set([...Object.keys(a[m]), ...Object.keys(b[m])])) {
      const d = (a[m][id] ?? 0) - (b[m][id] ?? 0);
      if (Math.abs(d) > 1e-9) ops.push({ op: 'addIn', m, id, d });
    }
  }
  for (const [k, v] of Object.entries(cur.upgrades)) if (v !== base.upgrades[k]) ops.push({ op: 'max', k: `upgrades.${k}`, v });
  if (cur.elevator.stage !== base.elevator.stage) ops.push({ op: 'max', k: 'elevator.stage', v: cur.elevator.stage });
  if (cur.day !== base.day) ops.push({ op: 'max', k: 'day', v: cur.day });
  const newTools = cur.tools.filter((t) => !base.tools.includes(t));
  if (newTools.length) ops.push({ op: 'tools', v: newTools });
  for (const k of SET) if (JSON.stringify(cur[k]) !== JSON.stringify(base[k])) ops.push({ op: 'set', k, v: clone(cur[k]) });
  return ops;
}

// Apply operations to the live state. Amounts never go below zero (two people
// may have used the same cable at the same moment).
function apply(ops) {
  for (const o of ops) {
    if (o.op === 'add' && ADD.includes(o.k) && Number.isFinite(o.d)) {
      state[o.k] += o.d;
      if (o.k === 'heat') state.heat = Math.max(0, Math.min(100, state.heat));
      if (o.k === 'fuel' || o.k === 'reputation') state[o.k] = Math.max(0, state[o.k]);
    } else if (o.op === 'addIn' && Number.isFinite(o.d) && typeof o.id === 'string') {
      if (o.m === 'inventory') {
        const e = state.inventory.find((x) => x.item === o.id);
        const n = Math.max(0, Math.round((e?.count ?? 0) + o.d));
        if (e && n === 0) state.inventory.splice(state.inventory.indexOf(e), 1);
        else if (e) e.count = n;
        else if (n > 0) state.inventory.push({ item: o.id, count: n });
      } else if (o.m === 'metals' || o.m === 'donated') {
        const map = o.m === 'metals' ? state.metals : state.elevator.donated;
        const v = (map[o.id] ?? 0) + o.d;
        if (v > 1e-9) map[o.id] = v;
        else delete map[o.id];
      }
    } else if (o.op === 'max' && Number.isFinite(o.v)) {
      if (o.k === 'day') state.day = Math.max(state.day, o.v);
      else if (o.k === 'elevator.stage') state.elevator.stage = Math.max(state.elevator.stage, o.v);
      else if (o.k.startsWith('upgrades.')) {
        const key = o.k.slice(9);
        if (key in state.upgrades) state.upgrades[key] = Math.max(state.upgrades[key], o.v);
      }
    } else if (o.op === 'tools' && Array.isArray(o.v)) {
      for (const t of o.v) if (typeof t === 'string' && !state.tools.includes(t)) state.tools.push(t);
    } else if (o.op === 'set' && SET.includes(o.k) && o.v !== undefined) {
      // Checked like a save: send the result through replaceState's rules.
      replaceState({ ...clone(state), [o.k]: o.v });
    }
  }
}

export function startSharedCellar() {
  let base = null;        // guest: the last copy received from the host
  let lastSent = '';      // host: the last state sent out
  let dirty = false;      // host: friends changed something, save soon

  // ---- host ----
  onMessage('ops', (msg) => {
    if (myRole() !== 'host' || !Array.isArray(msg.ops)) return;
    apply(msg.ops.slice(0, 200));
    dirty = true;
  });
  onFriendJoined(() => { lastSent = ''; }); // send the whole world to the newcomer at once

  // ---- guest ----
  onMessage('world', (msg) => {
    if (myRole() !== 'guest' || !msg.state) return;
    const pending = base ? diff(state, base) : []; // what I changed that the host hasn't seen yet
    replaceState(msg.state);
    base = clone(state);
    apply(pending); // keep it on screen; it goes to the host on the next tick
  });

  onRoleChange((role) => {
    if (role === 'guest') {
      setSavingEnabled(false); // playing in a friend's cellar: never overwrite my own save
      base = null;
    } else if (role === null && base !== null) {
      base = null;
      setSavingEnabled(true);
      if (!loadGame()) resetState(); // back to my own cellar
    } else if (role === null) {
      setSavingEnabled(true);
    }
  });

  setInterval(() => {
    const role = myRole();
    if (role === 'host') {
      const now = JSON.stringify(state);
      if (now !== lastSent) { send({ t: 'world', state: JSON.parse(now) }); lastSent = now; }
      if (dirty) { dirty = false; saveGame(); } // friends' work is kept in the host's save
    } else if (role === 'guest' && base) {
      const ops = diff(state, base);
      if (ops.length) { send({ t: 'ops', ops }); base = clone(state); }
    }
  }, 250);
}
