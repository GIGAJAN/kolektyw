# The see-through windows of the works walls whose outside is a baked shape (#1175): the same real glass, bars and reveal as the foundry's
# (depot6_foundry_glass.gd). Where they lie: data/depot6/works_windows.json, written by tools/depot_foundry_windows.py.
class_name Depot6WorksGlass
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const BOARDS := 0.215   # m behind the wall's face: the boards of a shut room's window (`dark` in works.json) begin right behind its steel
const BOARD_W := 0.24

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
	var r := record(id, w, win)
	if r.has("pane"):   # its own glass (shells.json "steelWindow" keys): thick with dust where a pale wall stands close behind (#1273)
		cfg = cfg.merged({"steelWindow": (cfg["steelWindow"] as Dictionary).merged(r["pane"], true)}, true)
	Depot6FoundryGlass.draw(z, cfg, r, float(Depot6Works.data()["wallT"]), z.palette_name(Depot6Zone.WEAR_WALL.get(wall, wall)))
	if win.get("dark", false):
		_boards(z, w, r)

# Nobody looks into a shut room: upright boards nailed up behind the window, every other one a little further back, all of them lapping
# over the next and into the wall, so there is no slit between them even where a pane is gone.
static func _boards(z: Depot6Zone, w: Dictionary, r: Dictionary) -> void:
	var s := {"side": w["side"], "axis": Depot6Works.axis_of(w), "c": float(w["c"])}
	var half := float(r["w"]) * 0.5 + 0.01
	var n := maxi(2, roundi(half * 2.0 / BOARD_W))
	for i in n:
		var a := float(r["at"]) - half + half * 2.0 * i / n
		var back := BOARDS + 0.018 * (i % 2)
		Depot6Facade._b(z, s, maxf(a - 0.015, float(r["at"]) - half), minf(a + half * 2.0 / n + 0.015, float(r["at"]) + half), float(r["y0"]), float(r["y1"]) + float(r["rise"]) + 0.01, -back, -back - 0.02, "js:js_wood_dark_heavy")
