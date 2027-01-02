# Hiding in the overgrown yard of depot 6 (#1275): deep inside the old boiler, or crouched in the tall grass, less of you can be made out.
# It only sets player_stealth.gd's `cover` (the guards, their torches and the HUD bar all read the visibility it scales); noise is untouched.
# Numbers: data/depot6/yard_hide.json.
class_name Depot6YardHide
extends Node

const GameData := preload("res://scripts/game_data.gd")

var _set := 1.0   # what this node last wrote: any other value in `cover` belongs to somebody else (under a car) and is left alone

func _process(_delta: float) -> void:
	var player := get_parent().get_node_or_null("Player") as CharacterBody3D
	if player == null or player.get("stealth") == null:
		return
	var stealth: Node = player.get("stealth")
	var now: float = stealth.cover
	if now != 1.0 and now != _set:
		return
	var st: Dictionary = player.stealth_state()
	# Your own torch gives you away wherever you are (stealth_sense.gd).
	_set = 1.0 if bool(st["torch"]) else cover_at(player.global_position, bool(st["crouched"]))
	stealth.cover = _set

## The share of your visibility left with your feet at `p` (1 = nothing hides you).
static func cover_at(p: Vector3, crouched: bool) -> float:
	var cfg := GameData.load_data("depot6/yard_hide")
	var works := Depot6Works.data()
	var b: Dictionary = works["BOILER"]
	var z0 := float(b["z"][0])
	var z1 := float(b["z"][1])
	if absf(p.x - float(b["x"])) < float(b["r"]) and p.z > z0 and p.z < z1:
		if p.y > float(b["y"]):
			return 1.0   # on top of it
		var bc: Dictionary = cfg["boiler"]
		return lerpf(1.0, float(bc["cover"]), clampf((z1 - p.z - float(bc["from_m"])) / (float(bc["full_m"]) - float(bc["from_m"])), 0.0, 1.0))
	if not crouched or p.y > 0.5:
		return 1.0
	var g: Dictionary = GameData.load_data("depot6/overgrown_yard")["grass"]
	var rc: Array = g["rect"]
	if p.x < float(rc[0]) or p.x > float(rc[1]) or p.z < float(rc[2]) or p.z > float(rc[3]):
		return 1.0
	for c: Array in g["clear"]:
		if p.x > float(c[0]) and p.x < float(c[1]) and p.z > float(c[2]) and p.z < float(c[3]):
			return 1.0
	var gc: Dictionary = cfg["grass"]
	var thick := clampf((Depot6OvergrownYard._off_slabs(works, Vector2(p.x, p.z)) - float(g["path"])) / float(gc["fade_m"]), 0.0, 1.0)
	thick *= clampf(minf(p.z - float(rc[2]), float(rc[3]) - p.z) / float(gc["end_m"]), 0.0, 1.0)
	return lerpf(1.0, float(gc["cover"]), thick)
