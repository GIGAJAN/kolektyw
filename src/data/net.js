// Tunable numbers for playing with friends (src/net/).
// Peer to peer over WebRTC: PeerJS's free public broker only introduces the
// browsers to each other; after that, game data goes straight between them.
export const NET = {
  peerjsUrl: 'https://cdn.jsdelivr.net/npm/peerjs@1.5.4/dist/peerjs.min.js',
  idPrefix: 'zlomiarz-kolektyw-', // + the room code; the host's address on the broker
  codeLetters: 'ABCDEFGHJKLMNPQRSTUVWXYZ', // no I or O, so a code read aloud is never mistaken
  codeLength: 4,
  maxPlayers: 3,          // the host and two friends
  sendPerSecond: 10,      // how often you tell the others where you are
  smoothing: 10,          // how fast a friend's figure catches up with their real spot (higher = snappier)
  forgetAfter: 5,         // seconds without news before a friend's figure is hidden
};

// Each player gets a jacket colour by their place in the room (moodboard palette).
export const PLAYER_COLOURS = [
  { jacket: 0x5a4632, name: '#e0b25a' }, // host: plank-brown jacket, brass name
  { jacket: 0x3d5a3a, name: '#9fdc7a' }, // board-green jacket
  { jacket: 0x8a4a35, name: '#ff8a3c' }, // brick-red jacket
];

// A friend's body is solid (src/net/avatars.js): a crouching friend is a step you can jump
// onto, and from their back you reach ledges you can't reach alone (alone: about 1.4 m).
// Heights are metres above the friend's feet; the ledge in the depot is 2.2 m.
export const BOOST = {
  half: 0.3,        // half the width of a friend's box
  standTop: 1.5,    // standing: shoulder height, too high to jump onto alone, so they have to crouch
  crouchTop: 1.0,   // crouching: from their back you reach about 2.4 m
  proneTop: 0.35,   // lying down
  ledgeHeight: 2.2, // the depot's boost ledge (src/raid/depotLedge.js): alone ~1.4 m, from a back ~2.4 m
};
