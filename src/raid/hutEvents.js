// Rolled once per raid, before you arrive: is anyone in the guards' hut tonight?
//   10%  both guards at the table with a bottle (and the TV on)
//   20%  one of them asleep on the sofa, his dog asleep at his feet
//   70%  nobody: both on patrol
// The chances are in src/data/guards.js (HUT_TUNING). The guards' side of it
// (sitting, waking up, walking out through the door) is in guardAI.js.
import { HUT_TUNING as H } from '../data/guards.js';

/**
 * posts: the two GuardPosts, freshly reset. hut: from createGuardHut().
 * force: 'asleep' | 'vodka' | 'none' to skip the dice (debug and the test page).
 * Returns what happened: 'vodka', 'asleep' or 'none'.
 */
export function rollHutEvent(posts, hut, force = null) {
  for (const p of posts) { p.hut = hut; }
  if (posts.length >= 2) { posts[0].partner = posts[1]; posts[1].partner = posts[0]; }

  const r = Math.random();
  const kind = force ?? (r < H.vodkaChance ? 'vodka' : r < H.vodkaChance + H.asleepChance ? 'asleep' : 'none');

  if (kind === 'vodka' && posts.length >= 2) {
    posts[0].restAt('vodka', hut.seats.stools[0], hut.dogSpots.stove);
    posts[1].restAt('vodka', hut.seats.stools[1], hut.dogSpots.floor);
  } else if (kind === 'asleep') {
    const sleeper = posts[Math.floor(Math.random() * posts.length)];
    sleeper.restAt('asleep', hut.seats.sofa, hut.dogSpots.sofa);
  }
  return kind;
}

/** What the hut looks and sounds like right now, from what the guards are doing. */
export function hutMood(posts) {
  const vodka = posts.some((p) => p.state === 'vodka');
  const someone = vodka || posts.some((p) => p.state === 'asleep');
  return { someone, vodka, tv: vodka, feast: vodka };
}
