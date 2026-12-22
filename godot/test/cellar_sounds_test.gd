# Headless test of the cellar room sounds (#659, scripts/cellar_sounds.gd + data/cellarSounds.json):
#  - every drip is in the corridor or the flooded end, none in the den, and the old one-room drips are gone;
#  - the heat-node hum and knocks are inside the heat node, knocks 20-60 s apart;
#  - the buzz sits on the flickering bulb (0.3 m) and fires once per change of the lamp's state, never otherwise;
#  - at the den centre the heat node is quieter than the stove, with Godot's own 3D falloff (numbers printed).
#   godot --headless --path godot -s res://test/cellar_sounds_test.gd
# Prints "CELLAR_SOUNDS OK" (exit 0) or "CELLAR_SOUNDS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const LAYOUT := "res://data/cellar/layout.json"
const EYE := 1.6

var _place: Node3D
var _ticks := 0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "cellar"
	_place = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_place)
	current_scene = _place

func _physics_process(_delta: float) -> bool:
	_ticks += 1
	if _ticks < 3:
		return false
	var why := _check()
	if why != "":
		print("CELLAR_SOUNDS FAIL: ", why)
		quit(1)
	else:
		print("CELLAR_SOUNDS OK")
		quit(0)
	return true

# Linear gain at `dist`, as AudioStreamPlayer3D does it (inverse distance, capped at +3 dB, fading to max_distance).
func _gain(volume: float, unit_size: float, dist: float) -> float:
	var max_distance := float(GameData.load_data("audio")["AUDIO"]["maxDistance"])
	var db := minf(Sfx.db(volume) + linear_to_db(unit_size / maxf(dist, 0.001)), 3.0)
	return db_to_linear(db) * maxf(0.0, 1.0 - dist / max_distance)

func _inside(p: Vector3, a: Array, b: Array) -> bool:
	return p.x >= float(a[0]) and p.x <= float(b[0]) and p.z >= float(a[1]) and p.z <= float(b[1])

func _check() -> String:
	var s := _place.get_node_or_null("Sounds/CellarSounds")
	if s == null:
		return "no Sounds/CellarSounds node"
	var lay := JSON.parse_string(FileAccess.get_file_as_string(LAYOUT)) as Dictionary
	var rooms := {}
	for r in lay["rooms"]:
		rooms[r["id"]] = r
	var north := 0.0  # the flooded end reaches past the walkable corridor
	for solid in lay["solids"]:
		if solid["id"] == "dead_end_water":
			north = float(solid["a"][2])
	var cor: Dictionary = rooms["corridor"]
	var cor_a := [cor["a"][0], north]

	var in_water := 0
	for d in s.drips:
		var p: Vector3 = d["node"].global_position
		if _inside(p, rooms["den"]["a"], rooms["den"]["b"]):
			return "a drip in the dry den %s" % p
		if not _inside(p, cor_a, cor["b"]):
			return "a drip outside the corridor and the flooded end %s" % p
		in_water += int(p.z <= -9.0)
	if in_water < 2 or in_water > 3 or s.drips.size() - in_water < 1:
		return "%d drips in the water and %d in the corridor" % [in_water, s.drips.size() - in_water]
	for spot in GameData.load_data("place_setup")["cellar"]["sounds"]["spots"]:
		if String(str(spot)).contains("drip"):
			return "place_setup.json still plays drips of its own"
	print("drips: %d in the flooded end, %d under the pipe" % [in_water, s.drips.size() - in_water])

	var heat: Array = [s.hum]
	heat.append_array(s.knocks)
	for e in heat:
		if not _inside(e.global_position, rooms["heat_node"]["a"], rooms["heat_node"]["b"]):
			return "%s is outside the heat node %s" % [e.name, e.global_position]
	var cfg := GameData.load_data("cellarSounds")["CELLAR_SOUNDS"] as Dictionary
	var gap: Array = cfg["heatNode"]["knock"]["gap"]
	if float(gap[0]) < 20.0 or float(gap[1]) > 60.0 or float(gap[1]) <= float(gap[0]):
		return "knock gap %s is not irregular within 20-60 s" % [gap]

	# The stove: the fire loop the place really plays when idle, and the data's idleVolume.
	var ear := Vector3(0.0, EYE, 0.0)
	var fire: Dictionary = {}
	for loop in GameData.load_data("place_setup")["cellar"]["sounds"]["loops"]:
		if loop["file"] == "fire":
			fire = loop
	var at := Vector3(fire["position"][0], fire["position"][1], fire["position"][2])
	var fire_gain := _gain(float(fire["volume"]), float(fire["unitSize"]), ear.distance_to(at))
	var idle_gain := _gain(float(cfg["stove"]["idleVolume"]), float(cfg["stove"]["refDistance"]), ear.distance_to(at))
	var hum_cfg: Dictionary = cfg["heatNode"]["hum"]
	var hum_gain := _gain(float(hum_cfg["volume"]), float(hum_cfg["refDistance"]), ear.distance_to(s.hum.global_position))
	var knock_gain := 0.0
	for k in s.knocks:
		knock_gain = maxf(knock_gain, _gain(float(cfg["heatNode"]["knock"]["volume"]), float(cfg["heatNode"]["knock"]["refDistance"]), ear.distance_to(k.global_position)))
	print("den centre: fire %.3f (at %.1f m), stove idleVolume %.3f, hum %.3f (at %.1f m), loudest knock %.3f" % [fire_gain, ear.distance_to(at), idle_gain, hum_gain, ear.distance_to(s.hum.global_position), knock_gain])
	for z in [-3.8, -5.0, -6.2]:
		var e := Vector3(0.0 if z < -4.0 else 3.6, EYE, z)
		print("hum at %s: %.3f" % [e, _gain(float(hum_cfg["volume"]), float(hum_cfg["refDistance"]), e.distance_to(s.hum.global_position))])
	if maxf(hum_gain, knock_gain) >= minf(fire_gain, idle_gain):
		return "the heat node is as loud as the stove in the den"

	var lamp: Node3D = null
	for l in _place.find_children("*", "OmniLight3D", true, false):
		if l.has_signal("switched"):
			lamp = l
	if lamp == null or s.bulb == null:
		return "no flickering bulb or no buzz emitter"
	if s.bulb.global_position.distance_to(lamp.global_position) > 0.3:
		return "the buzz is %.2f m from the bulb" % s.bulb.global_position.distance_to(lamp.global_position)
	lamp.set_process(false)
	var before: int = s.buzz_count
	var changes := 0
	for i in 36000:
		var was: bool = lamp.call("is_on")
		var heard: int = s.buzz_count
		lamp.call("_process", 1.0 / 60.0)
		var changed: bool = lamp.call("is_on") != was
		changes += int(changed)
		if s.buzz_count - heard != int(changed):
			return "buzz fired %d times in a step where the lamp %s" % [s.buzz_count - heard, "changed" if changed else "did not change"]
	print("buzz: %d for %d changes of the bulb in 10 min" % [s.buzz_count - before, changes])
	if changes < 40:
		return "the bulb changed only %d times" % changes
	return ""
