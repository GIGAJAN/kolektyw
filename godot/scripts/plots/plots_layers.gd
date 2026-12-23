# Render layers of the allotments' buildings (#1001, #1008): each building throws its own lamp's shadow only, so its meshes are
# also put on a layer of its own (they stay on layer 1, so the eyes and the torch see them as before). Value = 1 << bit.
# Bits taken game-wide, check here before giving out another:
#   0      everything (the default)
#   1      title_key.gd HOLD (the title screen's torch)
#   11     the anvil's lamp, behind the stove shed (here, #1049)
#   12     the shed you put up yourself (here)
#   13     lean-to          (here)
#   14     watchman's hut   (here)
#   15     gate lamp        (here)
#   16     space elevator   (here)
#   17     bench shed       (here)
#   18     station_photo.gd HOUSE_LAYER
#   19     the player's hands (player.gd, fp_arms.gd, cuffs.gd, throwing.gd): only the hands camera sees it
extends RefCounted

const ANVIL := 1 << 11
const BUILT_SHED := 1 << 12
const LEAN_TO := 1 << 13
const GUARDHOUSE := 1 << 14
const GATE_LAMP := 1 << 15  # not one building: what stands in the light of the lamp by the gate (site.json lamp.shadowOf, #1010)
const ELEVATOR := 1 << 16
const BENCH_SHED := 1 << 17
