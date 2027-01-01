# The drunk's eye: one stealth indicator instead of two bars (#322)

> **Noise bar while sneaking (#545):** `godot/scripts/noise_bar.gd` (numbers: `NOISE_BAR` in `stealth.json`). One thin bar (in the top-left corner since, always on in a raid), with your noise level 1..100 written on it. A pale tick is the hearing threshold of the guard most able to hear you (read from the eye's tick), a brown tick with a notch the same for the guards' DOGS (a dog tells the bar every sniff: `set_dog`); the fill goes red where your noise reaches a tick. A small dog next to the bar shows while a dog is near and you crouch, or while one hears you: dim = it finds nothing, bright with scent wisps = a nose has you, blinking with an ear arc = ears have you. The dog has no eyes in this game: "sees you" is its nose.
> Your steps (#931) are as loud as your real speed: full at the full pace of a walk, run or creep on your own legs, down to 0.2 of it when you barely move (`NOISE.paceFloor` / `paceFrom` / `paceFull`).

> **Godot port (#526):** `godot/scripts/stealth_eye.gd` + `stealth_eye_draw.gd`, fed by `player_stealth.gd` and the pure maths in `stealth_sense.gd`; numbers in `godot/data/stealth.json`. Guards do not exist in Godot yet, so the eye has no threshold tick (`set_tick` takes one later) and mirrors your own visibility.
> Moonlight through the depot 6 hall windows and roof (#582) is one more light in the visibility number: typical patch 17 standing still
> (21 walking) against 6 (8) in the dark hall and 24 (30) under a lamp; it eases in and out over 0.3 s (`LIGHT.moonPatch`, `moonSmooth`).
> Only feet and shins lit (the pale floor under you, body in the dark) counts at half (`moonFeet`): 12 standing still, 15 walking.
>
> In a joint raid the guest's eye and bars get their ticks from the host's brains, through the same `set_tick` / `set_dog` calls (#914, `net_guards.gd`).
>
> Arm's reach (#1085): while a guard is within 0.8 m of you, his tick on both bars drops to 1, so the visibility bar turns red and
> the eye opens wide, as when you are seen. It lasts the 0.6 s before he goes for you, or until you get out of reach.
>
> **Status: BUILT (#322): `src/raid/stealthEye.js` + `eyeDraw.js`, numbers in `EYE_HUD` in `src/data/stealth.js`. Planned and agreed on 6 December 2026.** It replaces the two stealth bars
> HAŁAS / WIDOCZNOŚĆ (`src/raid/stealthBars.js`) with one bloodshot, tired eye under the crosshair.
> Live sketch: open `tools/eye-preview.html` (three fixed states plus an eye driven by sliders).
> (`stealthBars.js` is gone; there was no "show bars" setting.)

## 1. Why

- Feedback from playtests: the two bars in the corner pull your eyes away from the game. Everything you need while
  sneaking should sit at the crosshair, like the compact HUD of early Unreal Tournament
  (reference video: https://www.youtube.com/watch?v=vhdv19GP6C4). We take its **layout**, not its look.
- An eye says "can they see me?" without words or numbers, and a drunk's eye fits the game's warm, rough humour.

## 2. Decisions already made

| Question | Decision |
|---|---|
| Style | Creepy, about **70/100 realism**: the most realistic eye that still reads as late PS1 / early PS2. Not a photo. |
| Files | **None.** Drawn in code on a `<canvas>`; no images, no photos (moodboard: no photorealism). |
| Size | Texture **128 × 64 px**, shown upscaled with no smoothing (`image-rendering: pixelated`), about **96 × 48 CSS px** on screen. |
| Place | Centred, just **under the crosshair**, about 60% opaque when calm so it never hides what is in front of you. |
| Reference | A photo of a friend's eyes (private, **not** in the repo): pale grey-blue irises, narrowed eyes, heavy upper lid, crow's feet, bags. |
| Limits | No blood, no gore, no jump scares. Unsettling, not shocking. |
| Rejected | 100% realism (needs a photo file, against the moodboard); flat icon (too cartoonish). |
| Layout (Godot, Dec 2026) | The eye shows **only while crouched** (0.2 s fade) and is almost transparent (25% calm, 45% when seen). The **noise and visibility bars** sit in the top-left corner under the clock tape, always on in a raid, each with a tiny label (HAŁAS / WIDOCZNOŚĆ), a pale tick for a guard's threshold (see "Several watchers" below), red where you reach it. The centre of the screen is empty unless you crouch (eye) or aim at something (`[E]` prompt). |

## 3. What the eye shows

The eye keeps the same maths as the bars today: the visibility and noise levels (1–100) and a guard's
threshold (the "tick") from `detection.js`. Only the drawing changes.

| Signal | Bars today | The eye |
|---|---|---|
| **WIDOCZNOŚĆ** (visibility) | fill length | **How open the eye is.** Below the threshold it grows from a slit to about 80% open. At or above it: wide open. |
| Above the visibility threshold | fill turns orange | Wide open, whiter-red sclera, many veins, thin fire-orange rim `#ff8a3c`. |
| **HAŁAS** (noise) | second bar | **Veins throb** in time with your noise; the eye twitches 1 px on a loud step. |
| Above the hearing threshold | second bar turns orange | The red lid rims flash briefly. |
| Flashlight on you | (none) | The **pupil shrinks** (6 px → 3.4 px). |
| No guard near | no tick | Eye stays calm: half shut, few veins, no rim. |

### The three key states

1. **Hidden**: a narrow slit, the lid almost closed, the pupil barely visible.
2. **Near the threshold**: half open, a few veins from the corners.
3. **Seen**: wide open, redder sclera, clear veins, orange rim.

While a guard is only unsure of you (Godot, #1092) the eye and bars show your level against his tick as usual: no extra mark.
After about 2.5 s of it he walks over (you see him move and his torch turn to the spot): that is the moment to creep away.
The tick drops as he comes closer.

**Several watchers (Godot, #1284).** Every bar counts all guards and dogs, each on its own, so one never calms another:
HAŁAS takes the guard (pale tick) and the dog (brown tick) most able to hear you, WIDOCZNOŚĆ and the eye the guard most
able to see you. These may be different men. Every guard keeps his own entry on the eye (`scripts/npc/hud_ticks.gd`).
Red is decided on your real value, not the rounded number on the bar. When a guard's torch is on you he judges the torch
light, so his visibility tick slides down the bar by the same share: red exactly when he sees you.

## 4. How it is drawn (the recipe)

All in one canvas pass per redraw (every 0.1 s like the bars, plus during a blink):

- **Almond shape:** upper and lower lid curves; the upper lid droops. How far they open comes from section 3.
- **Eyeball as a sphere:** lit from above; the sclera darkens and reddens towards the corners; the upper lid casts
  a shadow on the eye.
- **Iris:** pale grey-blue with radial fibres, a darker rim (limbus), a warm ring around the pupil.
- **Wet look:** one bright and one faint highlight on the cornea, a moist line along the lower lid.
- **Veins:** thin, branching, made once from the corners inward; more of them show as visibility rises.
- **Skin:** lids with a fold line, pores (noise), red lid rims, a dark bag under the eye; fades into black around.
- **PS1 finish:** grain plus 4 × 4 Bayer dithering, colours cut to 5 bits per channel, a 1 px jitter now and then.
- **Drunk idle:** a slow blink every 4–7 s (sometimes a double blink); the lid shuts slower than it opens.

The working sketch of all of this is `tools/eye-preview.html`; the real code can start from it.

## 5. Colours

New colours are in the moodboard palette (rows marked #322). Existing ones reused: pupil `#0b0c0a` (the
hiding-spot near-black) and the alarm rim `#ff8a3c` (fire orange, as on the bars today).

| Hex | Use |
|---|---|
| `#dcc6b4` | Dirty, pinkish white of the eye |
| `#b8786c` | Reddened sclera at the corners and in the "seen" state |
| `#8a2a24` / `#6a1a18` | Veins / the darkest veins |
| `#a3433a` | Red lid rims |
| `#9a7262` | Lid skin at night (crease `#5e4034`) |
| `#4a3330` | Bag under the eye |
| `#93a6b2` / `#4c5a62` | Iris light / dark, warm ring `#8a7a5a` |
| `#e2bcac` | Wet line on the lower lid |

## 6. Code plan

- New file `src/raid/stealthEye.js`: draws the eye; same public functions as `stealthBars.js`
  (`setWatchers`, `setAlarmNoise`, show/hide) so the places that use the bars don't change.
- Numbers (sizes, blink timing, pupil sizes, opacity, vein counts) in `src/data/stealth.js` under `EYE`.
- `stealthBars.js` is removed once the eye works; its imports point to the new file.
- Settings: if there is a "show bars" option, it becomes "show the eye".
- Moodboard "🎚️ Raid HUD" section: replace the bar description with the eye (in the build PR).

## 7. How to test (when built)

- `?debug&scene=depot`: stand in shadow and crouch → a slit.
- Step under a lamp or into a guard's torch → the eye opens; at the threshold the orange rim appears; the pupil
  shrinks in the torch light.
- Run on gravel → the veins throb; above the hearing threshold the lid rims flash.
- Wait → the eye blinks by itself, slowly.
- The two old bars are gone.
