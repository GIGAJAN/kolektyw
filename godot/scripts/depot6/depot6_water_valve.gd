# The big valve of the old water works (#1125): look at the wheel and hold E. It turns slowly and screeches (the guards hear it);
# let go and it stays as far as you got. Fully open, the three basins run dry and what lies on their floors can be taken.
# Until then the sunk pieces are neither seen nor picked up. The basins are full again each time the place is built (a new raid).
# In a joint raid the valve is one for the whole room, like the main switch of an electrical box (net_loot.gd levers).
# Numbers and words: data/depot6/water_station.json "drain". Added by depot6_builder.gd after the loot. Test: depot6_water_valve_test.gd.
class_name Depot6WaterValve
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const Sound := preload("res://scripts/depot6/depot6_water_sound.gd")

var place_id := "depot"
var box_id := "water_valve"   # its name for NetLoot
var net_loot: Node = null     # tests only
var opened := false
var turned := 0.0             # seconds of work done
var level := 0.0              # the water's surface now
var it: InteractableScript

var _d: Dictionary
var _cfg: Dictionary
var _floor := 0.0
var _full := 0.0
var _water: Node3D
var _floors: Node
var _loot: Node
var _wheel: Node3D
var _afloat: Array = []       # [node, height it comes to rest at, metres over the surface]
var _screech: AudioStreamPlayer3D
var _run_off: AudioStreamPlayer3D

# zone = the water works' zone node (its water and floors), loot = the spawner of the rolled pieces.
func setup(zone: Node3D, loot: Node) -> void:
	name = "WaterValve"
	_d = GameData.load_data("depot6/water_station")
	_cfg = _d["drain"]
	_full = float(_d["basins"]["water"])
	_floor = float(_d["basins"]["floor"])
	level = _full
	_water = zone.get_node("BasinWater")
	_floors = zone.get_node("BasinFloors")
	_loot = loot

func _ready() -> void:
	var w: Array = _cfg["wheelAt"]
	position = Vector3(w[0], w[1], w[2])
	_wheel = _piece("valve_wheel")
	if _wheel != null:
		add_child(_wheel)
	for q: Dictionary in _cfg["afloat"]:
		var n := _piece(String(q["piece"]))
		if n != null:
			n.top_level = true
			add_child(n)
			n.global_position = Vector3(q["at"][0], q["at"][1], q["at"][2])
			_afloat.append([n, float(q["rest"]), float(q["at"][1]) - _full])
	it = InteractableScript.new()
	it.prompt_text = String(_cfg["prompt"])
	it.hold_seconds = float(_cfg["seconds"])
	it.add_box(Vector3(0.95, 0.6, 0.75), Vector3(0, 0, -0.2))
	add_child(it)
	it.used.connect(_on_used)
	_loot.child_entered_tree.connect(_on_piece, CONNECT_DEFERRED)   # a piece given back to the room lies under water too
	_turn_wheel()
	_sink()
	var shared := NetLoot.shared(self)
	if shared != null:
		shared.register_lever(self)

func _physics_process(delta: float) -> void:
	if opened:
		return
	var by := _worker()
	if by != null:
		turned = minf(turned + delta, float(_cfg["seconds"]))
		_turn_wheel()
		var stealth: Variant = by.get("stealth")
		if stealth != null:
			stealth.bump_noise(float(_cfg["noise"]["level"]), float(_cfg["noise"]["holdS"]))
	else:   # hands off: only the rest is left to do
		it.hold_seconds = maxf(0.2, float(_cfg["seconds"]) - turned)
		if turned > 0.0:
			it.prompt_text = String(_cfg["promptMore"])
	_sound(by != null)

func _process(delta: float) -> void:
	if not opened or level <= _floor:
		return
	level = maxf(_floor, level - delta * (_full - _floor) / float(_cfg["drainSeconds"]))
	_sink()
	if level <= _floor and _run_off != null:
		_run_off.queue_free()
		_run_off = null

# The player whose hands are on the wheel now.
func _worker() -> Node:
	if not it.is_aimed:
		return null
	for p in get_tree().get_nodes_in_group("player"):
		var hands: Variant = p.get("interactor")
		if hands != null and hands.aimed == it and hands.progress > 0.0:
			return p
	return null

func _on_used() -> void:
	if opened:
		return
	var by := _worker()
	var shared := NetLoot.shared(self)
	if shared != null:
		shared.set_lever(self, false)   # the host tells everybody, me too
	else:
		set_live(false)
	var stealth: Variant = by.get("stealth") if by != null else null
	if stealth != null:
		stealth.bump_noise(float(_cfg["openNoise"]["level"]), float(_cfg["openNoise"]["holdS"]))

# NetLoot's word for every lever: false = the valve is open.
func set_live(on: bool) -> void:
	if on or opened:
		return
	opened = true
	turned = float(_cfg["seconds"])
	it.enabled = false
	_turn_wheel()
	_sound(false)
	Sound.play_at(self, "clunk", float(_cfg["volume"]["clunk"]))
	_run_off = Sound.player(self, "drain", float(_cfg["volume"]["drain"]))
	if _run_off != null:
		_run_off.top_level = true
		_run_off.global_position = Vector3(_d["basins"]["cells"][2][1], _floor, _d["mains"][0][2])   # where the main leaves the basins
		_run_off.play()

func _turn_wheel() -> void:
	if _wheel != null:   # the wheel is modelled across its own z; the spindle leans towards the step
		var axis := Basis(Vector3.RIGHT, deg_to_rad(float(_cfg["wheelTilt"])))
		_wheel.basis = axis * Basis(Vector3.BACK, TAU * float(_cfg["wheelTurns"]) * turned / float(_cfg["seconds"]))

# Everything that hangs on the height of the water.
func _sink() -> void:
	var left := level - _floor
	_water.position.y = level - _full
	_water.visible = left > 0.02
	_floors.set_meta("surface", "water" if left > float(_cfg["wetBelow"]) else "puddle")
	for a: Array in _afloat:
		a[0].global_position.y = maxf(a[1], level + a[2])
	for n in _loot.get_children():
		_on_piece(n)

func _on_piece(n: Node) -> void:
	if not is_instance_valid(n) or not n is Node3D or n.get("dropped") != false or not _in_basin(n.global_position):
		return   # what a player drops in stays within reach
	var out: bool = level - n.global_position.y < float(_cfg["lootShows"])
	(n as Node3D).visible = out
	for c in n.get_children():
		if c is InteractableScript:
			c.enabled = out

func _in_basin(p: Vector3) -> bool:
	return p.y < 0.0 and (_d["basins"]["cells"] as Array).any(func(c: Array) -> bool: return p.x > c[0] and p.x < c[1] and p.z > c[2] and p.z < c[3])

func _sound(working: bool) -> void:
	if working and _screech == null:
		_screech = Sound.player(self, "screech", float(_cfg["volume"]["screech"]))
		if _screech != null:
			_screech.play()
	elif not working and _screech != null:
		_screech.queue_free()
		_screech = null

# One piece of the water works' prop set as a node of its own (it moves, so it cannot be merged); null = not baked.
static func _piece(id: String) -> Node3D:
	var layers: Array = Depot6Shapes._load("water").get(id, [])
	if layers.is_empty():
		return null
	var out := Node3D.new()
	out.name = id
	for m: Dictionary in layers:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = m["pos"]
		arrays[Mesh.ARRAY_NORMAL] = m["nrm"]
		arrays[Mesh.ARRAY_TEX_UV] = m["uv"]
		arrays[Mesh.ARRAY_INDEX] = m["idx"]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, m["material"])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.visibility_range_end = 60.0
		out.add_child(mi)
	return out
