# Handover: the railway guard

Written at the end of a long chat session so the next session — a person or Claude Code —
can pick the work up without rediscovering any of it.

> **If you are Claude Code and someone just pointed you here:** read `CLAUDE.md` first (the
> rules), then this file (what exists and what hurt), then `docs/ROADMAP.md` (what is next).
> The traps section below is the part that will save you an afternoon.

## What was built

An enemy for the railway depot: an **OKT guard with a dog**. He does not arrest the player
— he asks for a bribe, and if he does not get one he lets the dog off the lead.

| File | What it holds |
|---|---|
| `docs/NPC_RAILWAY_GUARD.md` | The agreed character design: looks, face, uniform, states, every line he says |
| `src/data/guards.js` | All tunable numbers, the Russian name tables, all dialogue |
| `src/raid/guardModel.js` | The man. Boxes and cylinders only, two body variants |
| `src/raid/dogModel.js` | The dog |
| `src/raid/guardAI.js` | The behaviour: patrol → shakedown → paid, or dog → chase → give up |
| `src/raid/depot.js` | The raid scene, wired into `src/main.js` behind `?scene=depot` |
| `guard-room.html` | Character viewer: him standing in the test room, with switches |
| `guard-test.html` | Forwards to `index.html?scene=depot` |

Three things make him work as a *game* element, and they are easy to break by accident:

1. **Standing still makes the player unhearable.** Freezing is the counter-play to his ears.
2. **His flashlight beam sways** ±25°, so whether he sees you depends on the moment.
3. **The dog's nose ignores walls.** Hiding behind a crate stops the man, never the dog.
   The dog is faster than a sprinting player, so the answer is sausage, not running.

## Branches and pull requests

| | What | Base | Note |
|---|---|---|---|
| **#42** | Project skeleton, then the brick boiler house | `main` | Maciej's. Merge this first |
| **#41** | Three roles: adds the Trader | `main` | Changes `CLAUDE.md`, `README.md`, `docs/*` |
| **#55** | The guard: models, behaviour, docs, test pages | `main` | Standalone, no shared files touched |
| **#57** | Wires the raid into the game behind `?scene=depot` | **`2-project-skeleton`** | Sits on #42 on purpose |
| `pre-guard-integration` | Branch pointing at the game exactly before the integration | — | The rollback point |

Sensible order: **#41 → #42 → #55 → #57.** #57 targets Maciej's branch, not `main`, so the
skeleton stays in charge and nothing can land ahead of it.

### Three ways to undo the integration

1. Drop `?scene=depot` from the address — the raid simply does not start.
2. `git revert` the integration commit on `27-guard-integration` — it is the only commit
   that touches the game.
3. `git checkout pre-guard-integration` — the skeleton with none of the guard code.

## How to run it

- **Locally:** `python -m http.server 8123` in the repo folder, then
  `http://localhost:8123/`. Opening `index.html` by double-click does **not** work:
  browsers refuse ES modules over `file://`.
- **Publicly:** GitHub Pages is already serving this repo (it renders `README.md` today).
  As soon as #42 is merged, `index.html` takes that address over and the game is playable
  at `https://gigajan.github.io/kolektyw/` with nothing to install.
- `?scene=depot` works in both.

## Traps already paid for

Every one of these cost real time. Do not pay for them twice.

**`Object3D.position` is read-only in three.js.** It is defined with
`Object.defineProperties` and no writable flag, so `Object.assign(mesh, { position: ... })`
throws in a module (strict mode) and takes the whole page down. Always `position.set(...)`.
The same goes for `rotation`, `scale` and `quaternion`.

**The player's position is his eyes, 1.7 m up.** The dog runs at ankle height, so a
straight 3D distance between them never drops below about 1.7 m, and with a catch range of
1 m the dog could never catch anybody — the chase was unloseable. Compare distances
involving the player **on the ground plane** (`guardAI.js` has `groundDist` for this).

**A closed room plus a far camera means you see the back of a wall.** The first character
viewer "lost" the guard because `maxDistance` let the orbit camera leave the 12 m room.
Clamp the camera inside any closed space.

**A page that fails silently looks like a black screen.** Both HTML pages now carry a plain
(non-module) script that catches `error` and `unhandledrejection` and prints the message on
screen. Keep it. A readable error beats twenty minutes of guessing.

**ES modules in subfolders can fail on a host that serves them with the wrong MIME type.**
When a page has to work somewhere unknown, build it as one self-contained file and load
three.js by URL with a second CDN as a fallback.

**Build scripts that read from git do not see your working tree.** A fix that is not
committed is not in the build. Commit, then build.

**Three.js version is pinned to 0.160.0** in the import map, matching `index.html`. If you
bump it, bump it everywhere at once.

### How this code was verified without a browser

There is no browser in the session this was written in, so the model and the behaviour were
tested by building a **stand-in for three.js** (a few dozen lines: `Group`, `Mesh`,
geometries, `Vector3`, `Clock`) plus a fake DOM, importing the real modules against it and
running a thousand frames while driving the guard through every state. It caught the dog
bug above. If you do the same, make the stand-in define `position` as non-writable, exactly
as three.js does — otherwise it will not catch the `Object.assign` trap.

## Decisions still open

From `docs/NPC_RAILWAY_GUARD.md`, nobody has answered these yet:

1. Bribe with money, with a bottle, or both?
2. Being caught: instant fail, or does it only drop part of the bag, like **#28**?
3. Does he report the player, so Heat rises in the cellar even after a successful raid?
4. Does the dog remember a player who fed it, and bark less next time?

## What to do next

The guard is **M4** work. It is finished enough to leave alone, and it should not be pulled
into the main game loop before **M1** is playable. The real next step is still:

1. Merge the open pull requests in the order above.
2. **Issue #4: agree the item format** and create `state.js` and `data/items.js`. Nothing
   in M1 can be split three ways until that contract exists.
   **Consumables belong in that contract now**: vodka for the man, sausage for the dog. If
   they are added later, the contract has to be reopened and all three people's code with it.
3. Then M1, split as `docs/ROADMAP.md` lays it out. Whoever does **#12 (scene switching)**
   should do it early and own `src/main.js` for that milestone, so nobody else edits it.
   `depot.js` already exposes `maybeStartDepot({ force: true })` and `stop()`, which is the
   shape a scene switcher needs.
