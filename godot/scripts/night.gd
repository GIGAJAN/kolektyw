# The switch and the numbers of the night readability sample (#1083): data/night.json. While it is off nothing of it exists.
class_name Night
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static func on() -> bool:
	return String(GameData.load_data("night")["readability"]) == "on"

static func part(id: String) -> Dictionary:
	return GameData.load_data("night")[id]

## A weak warm light without shadow or shine: torchlight that has already hit something. Hang it under the player: his own lights do
## not count for stealth (player_stealth.gd).
static func glow(cfg: Dictionary) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Palette.TORCH_BULB
	l.light_energy = float(cfg["energy"])
	l.omni_range = float(cfg["range"])
	l.omni_attenuation = float(cfg["fade"])
	l.light_specular = 0.0
	l.light_cull_mask &= ~(1 << 19)   # not the hands in the picture (player.gd HANDS_LAYER)
	return l
