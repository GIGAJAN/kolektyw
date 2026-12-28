# The see-through windows of the works walls whose outside is a baked shape (#1175): the same real glass, bars and reveal as the foundry's
# (depot6_foundry_glass.gd). Where they lie: data/depot6/works_windows.json, written by tools/depot_foundry_windows.py.
class_name Depot6WorksGlass
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

# The baked window that belongs to window `win` of wall `w`.
static func record(id: String, w: Dictionary, win: Dictionary) -> Dictionary:
	for r: Dictionary in GameData.load_data("depot6/works_windows")["windows"]:
		if r["id"] == id and r["side"] == w["side"] and absf(float(r["c"]) - float(w["c"])) < 0.05 and absf(float(r["at"]) - float(win["at"])) < 0.05 and absf(float(r["y0"]) - float(win["sill"])) < 0.05:  # one window may stand over another
			return r
	push_error("no baked window in %s %s at %s: run tools/bake_depot_props.py" % [id, w["side"], win["at"]])
	return {}

# Its hole in the strip of wall behind the shape: a little larger, the reveal fills the rim.
static func hole(id: String, w: Dictionary, win: Dictionary) -> Array:
	var r := record(id, w, win)
	var half := float(r["w"]) * 0.5 + Depot6FoundryGlass.RIM
	return [float(r["at"]) - half, float(r["at"]) + half, Depot6FoundryGlass._lowest(r) - Depot6FoundryGlass.RIM, float(r["y1"]) + float(r["rise"]) + Depot6FoundryGlass.RIM]

static func window(z: Depot6Zone, id: String, w: Dictionary, win: Dictionary, cfg: Dictionary, wall: String) -> void:
	z.merge.wall_data = Vector2(float(w["y"][1]), z.wall_seed)
	Depot6FoundryGlass.draw(z, cfg, record(id, w, win), float(Depot6Works.data()["wallT"]), z.palette_name(Depot6Zone.WEAR_WALL.get(wall, wall)))
