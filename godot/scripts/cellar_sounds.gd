# The sounds of the rebuilt cellar rooms (#659): drips at the flooded end and under a leaking pipe, the hum and
# rare knocks of the heat node, and the buzz of the bad bulb. All numbers: data/cellarSounds.json.
# Added by place_sounds.gd. The emitters exist in --headless too (test/cellar_sounds_test.gd); Sfx plays nothing there.
extends Node3D

const Sfx := preload("res://scripts/sfx.gd")
const GameData := preload("res://scripts/game_data.gd")

var drips: Array = []  # {node, group, timer}
var hum: Node3D
var knocks: Array[Node3D] = []
var bulb: Node3D  # sits on the flickering lamp
var buzz_count := 0

var _cfg: Dictionary
var _knock_left := 0.0
var _hum_player: AudioStreamPlayer3D

func _ready() -> void:
	name = "CellarSounds"
	_cfg = GameData.load_data("cellarSounds")["CELLAR_SOUNDS"] as Dictionary
	for g in _cfg["drips"]["groups"]:
		for s in g["spots"]:
			drips.append({"node": _emitter("Drip%d" % drips.size(), _v3(s)), "group": g, "timer": _rnd(g["firstDelay"])})
	var node := _cfg["heatNode"] as Dictionary
	hum = _emitter("HeatHum", _v3(node["hum"]["position"]))
	for s in node["knock"]["spots"]:
		knocks.append(_emitter("Knock%d" % knocks.size(), _v3(s)))
	_knock_left = _rnd(node["knock"]["firstDelay"])
	_hum_player = Sfx.loop_at(hum, "pipeHum", float(node["hum"]["volume"]), float(node["hum"]["refDistance"]))
	_find_bulb.call_deferred()  # the lights may not be ready yet

# The buzz follows the lamp script's own state (scripts/lamp_flicker.gd), so sound and light always match.
func _find_bulb() -> void:
	var place := get_parent().get_parent()
	for l in place.find_children("*", "OmniLight3D", true, false):
		if l.has_signal("switched"):
			bulb = _emitter("BulbBuzz", to_local((l as Node3D).global_position))
			l.connect("switched", _on_bulb_switched)
			return

func _on_bulb_switched(_on: bool) -> void:
	buzz_count += 1
	var c := _cfg["bulbBuzz"] as Dictionary
	Sfx.play_at(bulb, "bulbBuzz", float(c["volume"]), float(c["refDistance"]))

func _process(delta: float) -> void:
	var drip := _cfg["drips"] as Dictionary
	for d in drips:
		d["timer"] = float(d["timer"]) - delta
		if float(d["timer"]) > 0.0:
			continue
		d["timer"] = _rnd(d["group"]["gap"])
		var p := Sfx.play_at(d["node"], String(d["group"]["sound"]), float(drip["volume"]) * _rnd(drip["volumeJitter"]), float(drip["refDistance"]))
		if p != null:
			p.pitch_scale = _rnd(drip["rate"])
	_knock_left -= delta
	if _knock_left <= 0.0:
		var k := _cfg["heatNode"]["knock"] as Dictionary
		_knock_left = _rnd(k["gap"])
		Sfx.play_at(knocks[randi() % knocks.size()], "pipeKnock", float(k["volume"]), float(k["refDistance"]))

func _exit_tree() -> void:
	Sfx.stop_loop(_hum_player)
	_hum_player = null
	for e in get_children():
		for p in e.get_children():
			if p is AudioStreamPlayer3D:
				p.stop()
				p.stream = null

func _emitter(node_name: String, at: Vector3) -> Node3D:
	var n := Marker3D.new()
	n.name = node_name
	n.position = at
	add_child(n)
	return n

static func _v3(d: Dictionary) -> Vector3:
	return Vector3(float(d["x"]), float(d["y"]), float(d["z"]))

static func _rnd(range_pair: Array) -> float:
	return randf_range(float(range_pair[0]), float(range_pair[1]))
