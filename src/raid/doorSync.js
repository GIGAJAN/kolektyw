// Doors in a shared depot: the host decides. A friend who presses F only asks ('gdoorreq', host only);
// the host moves the door and tells everyone ('gdoor'), and also lists every door's target in the guards' snapshot
// (so a friend who arrives later, or a restore for a new raid, reaches everyone).
// Message: { i: door index, w: target angle (0 = shut), q: 1 if crouched (quiet) }.
import { send, onMessage, myRole } from '../net/net.js';

export function createDoorSync({ mirroring }) {
  return {
    mirroring,
    request: (i, w, q) => send({ t: 'gdoorreq', i, w, q: q ? 1 : 0 }),
    announce: (i, w, q) => { if (myRole() === 'host') send({ t: 'gdoor', i, w, q: q ? 1 : 0 }); },
    /** Hook the messages up to the doors (doors.js remote()). */
    listen(doors) {
      onMessage('gdoorreq', (msg) => { if (myRole() === 'host') doors.remote(msg.i, msg.w, msg.q, true); });
      onMessage('gdoor', (msg) => { if (myRole() === 'guest' && msg.id === 'host') doors.remote(msg.i, msg.w, msg.q, false); });
    },
  };
}
