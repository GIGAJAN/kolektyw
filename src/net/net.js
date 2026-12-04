// Playing with friends: the connection. One player hosts a room (a 4-letter
// code), up to two friends join it. The host is the hub: everything a friend
// sends goes to the host, who passes it on to the other friend.
// Each player keeps their own save; we only share where everyone is, which
// building they're in (its seed) and which loot is gone.
//
// Messages (plain objects):
//   { t: 's', name, place, seed, x, z, yaw, moving, y, prone, lean, climb, hide }  where I am and what my body does (10 times a second)
//   { t: 'took', place, seed, netId }                  I picked up that piece of loot
//   { t: 'bye' }                                       I'm leaving
//   host only: { t: 'welcome', id, slot }  { t: 'full' }
// Everything that arrives is someone else's data: names are only ever shown as text.
import { NET } from '../data/net.js';

let peer = null;
let role = null;          // 'host', 'guest' or null (playing alone)
let code = null;
let myId = 'host';
let mySlot = 0;
let myName = (localStorage.getItem('zlomiarz-name') || 'Złomiarz').slice(0, 16);
const conns = new Map();  // host: friend's peer id -> connection; guest: 'host' -> connection
const friends = new Map(); // id -> { id, name, slot, place, seed, x, z, yaw, moving, seen }
const changeFns = new Set();
const tookFns = new Set();
const placeSeeds = new Map(); // place id -> the seed of the building I'm in there
const handlers = new Map();   // message type -> fn(msg), for other net modules (sharedCellar.js)
const joinedFns = new Set();  // host: a friend has just joined
const roleFns = new Set();    // I joined a room as a guest / I left a room
export const onMessage = (type, fn) => handlers.set(type, fn);
export const onFriendJoined = (fn) => joinedFns.add(fn);
export const onRoleChange = (fn) => roleFns.add(fn);
const roleChanged = () => { for (const fn of roleFns) fn(role); };

export const isOnline = () => role !== null;
export const roomCode = () => code;
export const myRole = () => role;
export const mySlotNo = () => mySlot;
export const playerName = () => myName;
export const myNetId = () => myId; // 'host' for the host, the PeerJS id for a friend
export const friendList = () => [...friends.values()];
export const onNetChange = (fn) => { changeFns.add(fn); return () => changeFns.delete(fn); };
export const onFriendTook = (fn) => tookFns.add(fn);
const changed = () => { for (const fn of changeFns) fn(); };

// Generated buildings: which seed I'm using, and which one a friend in the same place uses.
export const setPlaceSeed = (place, seed) => placeSeeds.set(place, seed);
export const placeSeed = (place) => placeSeeds.get(place) ?? 0;

// ---- the room's map: the host rolls every random building for the whole lobby ----
// roomSeeds: place id -> seed. The host owns it and sends it to everyone; when a place
// has been visited and then left by everybody, the host rolls a new building for it
// (a fresh building every expedition, like alone).
let roomSeeds = {};
const visited = new Set();
let myPlace = '';
const rollSeed = () => Math.floor(Math.random() * 4294967296);
const generatedPlaces = new Set(); // every random place, registered by generatedLocation.js
export const registerGeneratedPlace = (place) => generatedPlaces.add(place);
// Host: a building for every random place up front, so a friend who gets somewhere first still gets the host's map.
const rollAll = () => { for (const p of generatedPlaces) if (!(p in roomSeeds)) roomSeeds[p] = rollSeed(); };
const sendSeeds = () => send({ t: 'seeds', s: roomSeeds });

/** The seed a generated place should use in this room, or null when playing alone. */
export function roomSeedFor(place) {
  if (role === 'host') {
    if (!(place in roomSeeds)) { roomSeeds[place] = rollSeed(); sendSeeds(); }
    return roomSeeds[place];
  }
  if (role === 'guest') return place in roomSeeds ? roomSeeds[place] : friendSeedFor(place);
  return null;
}

// Host: once a second, roll a new building for any place everybody has left.
setInterval(() => {
  if (role !== 'host') return;
  const now = performance.now();
  const occupied = new Set([myPlace]);
  for (const f of friends.values()) if (now - f.seen < NET.forgetAfter * 1000) occupied.add(f.place);
  let changedSeeds = false;
  for (const place of Object.keys(roomSeeds)) {
    if (occupied.has(place)) visited.add(place);
    else if (visited.has(place)) { visited.delete(place); roomSeeds[place] = rollSeed(); changedSeeds = true; }
  }
  if (changedSeeds) sendSeeds();
}, 1000);
export function friendSeedFor(place) {
  const now = performance.now();
  for (const f of friends.values()) {
    if (f.place === place && now - f.seen < NET.forgetAfter * 1000) return f.seed;
  }
  return null;
}

export function setPlayerName(name) {
  myName = String(name || '').trim().slice(0, 16) || 'Złomiarz';
  localStorage.setItem('zlomiarz-name', myName);
}

// ---- hosting and joining ------------------------------------------------------

export async function hostRoom(name) {
  leaveRoom();
  setPlayerName(name);
  const Peer = await loadPeerJs();
  for (let attempt = 0; !peer && attempt < 5; attempt++) {
    const c = randomCode();
    try {
      peer = await openPeer(Peer, NET.idPrefix + c);
      code = c;
    } catch (e) {
      if (e.type !== 'unavailable-id') throw friendly(e); // that code is taken: roll another
    }
  }
  if (!peer) throw new Error('Nie udało się założyć pokoju. Spróbuj jeszcze raz.');
  role = 'host';
  myId = 'host';
  mySlot = 0;
  rollAll();
  peer.on('connection', (conn) => {
    conn.on('open', () => {
      if (conns.size >= NET.maxPlayers - 1) { conn.send({ t: 'full' }); setTimeout(() => conn.close(), 500); return; }
      const used = new Set([0, ...[...conns.values()].map((c) => c.slot)]);
      conn.slot = [1, 2, 3].find((s) => !used.has(s));
      conns.set(conn.peer, conn);
      conn.send({ t: 'welcome', id: conn.peer, slot: conn.slot });
      conn.send({ t: 'seeds', s: roomSeeds, id: 'host' }); // the room's map, straight away
      for (const fn of joinedFns) fn();
      changed();
    });
    conn.on('data', (msg) => {
      if (!msg || typeof msg !== 'object') return;
      msg.id = conn.peer; // the host decides who said it, so nobody can pretend to be someone else
      if (msg.t === 's') msg.slot = conn.slot;
      receive(msg);
      if (HOST_ONLY.has(msg.t)) return; // for the host's eyes only, not passed on
      for (const [id, c] of conns) if (id !== conn.peer && c.open) c.send(msg); // pass it on
    });
    conn.on('close', () => {
      conns.delete(conn.peer);
      receive({ t: 'bye', id: conn.peer });
      for (const c of conns.values()) if (c.open) c.send({ t: 'bye', id: conn.peer });
    });
  });
  watchErrors();
  roleChanged();
  changed();
}

export async function joinRoom(roomCodeText, name) {
  leaveRoom();
  setPlayerName(name);
  const c = String(roomCodeText || '').trim().toUpperCase();
  if (c.length !== NET.codeLength) throw new Error(`Kod pokoju ma ${NET.codeLength} litery.`);
  const Peer = await loadPeerJs();
  peer = await openPeer(Peer).catch((e) => { throw friendly(e); });
  const conn = peer.connect(NET.idPrefix + c, { reliable: true, serialization: 'json' }); // plain JSON: small and quick for our little messages
  try {
    await new Promise((resolve, reject) => {
      const timer = setTimeout(() => reject(new Error('Nikt nie odpowiada. Sprawdź kod.')), 10000);
      conn.on('open', () => { clearTimeout(timer); resolve(); });
      peer.on('error', (e) => { clearTimeout(timer); reject(friendly(e)); });
    });
  } catch (e) {
    leaveRoom();
    throw e;
  }
  role = 'guest';
  code = c;
  conns.set('host', conn);
  conn.on('data', (msg) => {
    if (!msg || typeof msg !== 'object') return;
    if (msg.t === 'welcome') { myId = msg.id; mySlot = msg.slot; changed(); return; }
    if (msg.t === 'full') { leaveRoom(); alertOnce('Pokój jest pełny (najwyżej 3 osoby).'); return; }
    if (msg.t === 's' && msg.id === undefined) return;
    receive(msg);
  });
  conn.on('close', () => { if (role === 'guest') { leaveRoom(); alertOnce('Gospodarz zamknął pokój.'); } });
  watchErrors();
  roleChanged();
  changed();
}

export function leaveRoom() {
  const was = role;
  if (role) send({ t: 'bye' });
  for (const c of conns.values()) c.close();
  conns.clear();
  friends.clear();
  peer?.destroy();
  peer = null;
  role = null;
  code = null;
  mySlot = 0;
  roomSeeds = {};
  visited.clear();
  if (was) roleChanged();
  changed();
}

// ---- sending and receiving ----------------------------------------------------

// Messages a friend sends only to the host (cellar changes, actions towards the guards).
const HOST_ONLY = new Set(['ops', 'gpay', 'gsausage', 'gdown', 'galarm', 'gwire', 'gdoorreq']);

// Host: a message for one friend only. id 'host' is me.
export function sendTo(id, msg) {
  if (role !== 'host') return;
  if (id === 'host') { receive({ ...msg, id: 'host' }); return; }
  const c = conns.get(id);
  if (c?.open) c.send({ ...msg, id: 'host' });
}

export function send(msg) {
  if (!role) return;
  msg.id = myId;
  if (msg.t === 's') { msg.slot = mySlot; msg.name = myName; myPlace = msg.place; }
  for (const c of conns.values()) if (c.open) c.send(msg);
}

function receive(msg) {
  if (msg.t === 's') {
    const isNew = !friends.has(msg.id);
    friends.set(msg.id, {
      id: msg.id,
      name: String(msg.name ?? '?').slice(0, 16),
      slot: Number(msg.slot) || 0,
      place: String(msg.place ?? ''),
      seed: Number(msg.seed) || 0,
      x: num(msg.x), z: num(msg.z), yaw: num(msg.yaw),
      moving: !!msg.moving,
      running: !!msg.running,
      crouch: !!msg.crouch,
      y: num(msg.y),                 // feet height
      prone: !!msg.prone,
      lean: Math.max(-1, Math.min(1, Number(msg.lean) || 0)),
      climb: !!msg.climb,
      hide: !!msg.hide,
      noise: Math.max(0, Math.min(1, Number(msg.noise) || 0)),
      vis: Math.max(0, Math.min(1, Number(msg.vis ?? 1))),
      seen: performance.now(),
    });
    if (isNew) changed();
  } else if (msg.t === 'took') {
    for (const fn of tookFns) fn({ place: String(msg.place), seed: Number(msg.seed) || 0, netId: Number(msg.netId) });
  } else if (msg.t === 'bye') {
    if (friends.delete(msg.id)) changed();
  } else if (msg.t === 'seeds') {
    if (role !== 'guest' || msg.id !== 'host' || !msg.s || typeof msg.s !== 'object') return;
    roomSeeds = {};
    for (const [place, seed] of Object.entries(msg.s)) if (Number.isFinite(seed)) roomSeeds[place] = seed >>> 0;
  } else {
    handlers.get(msg.t)?.(msg);
  }
}

const num = (v) => (Number.isFinite(Number(v)) ? Math.max(-1e4, Math.min(1e4, Number(v))) : 0);

// ---- PeerJS -------------------------------------------------------------------

let loading = null;
function loadPeerJs() {
  if (window.Peer) return Promise.resolve(window.Peer);
  loading ??= new Promise((resolve, reject) => {
    const s = document.createElement('script');
    s.src = NET.peerjsUrl;
    s.onload = () => resolve(window.Peer);
    s.onerror = () => { loading = null; reject(new Error('Brak internetu albo zablokowana biblioteka PeerJS.')); };
    document.head.appendChild(s);
  });
  return loading;
}

function openPeer(Peer, id) {
  return new Promise((resolve, reject) => {
    const p = id ? new Peer(id) : new Peer();
    const failed = (e) => { p.destroy(); reject(e); };
    p.on('error', failed);
    p.on('open', () => { p.off('error', failed); resolve(p); }); // later errors must not tear the room down
  });
}

function watchErrors() {
  peer?.on('disconnected', () => peer?.reconnect?.()); // lost the broker: friends still connected, try to come back
}

function friendly(e) {
  if (e?.type === 'peer-unavailable') return new Error('Nie ma pokoju o tym kodzie.');
  if (e?.type === 'network' || e?.type === 'server-error') return new Error('Nie da się połączyć z serwerem pośredniczącym. Sprawdź internet.');
  if (e?.type === 'browser-incompatible') return new Error('Ta przeglądarka nie obsługuje gry przez sieć.');
  return e instanceof Error ? e : new Error(String(e?.type ?? e));
}

function randomCode() {
  let c = '';
  for (let i = 0; i < NET.codeLength; i++) c += NET.codeLetters[Math.floor(Math.random() * NET.codeLetters.length)];
  return c;
}

let alertFn = (text) => console.warn(text);
export const onNetAlert = (fn) => { alertFn = fn; };
const alertOnce = (text) => alertFn(text);
