# An electrical box on a wall of depot 6 (#846, first stage of #845). Look at it and hold E: the camera walks up
# (walk_up_view.gd), the door swings open, the torch is the cursor, and a click or Enter pulls a thing out into the bag if it
# fits by weight. Opening and pulling make noise the guards hear. The game is NOT paused: the raid clock and the guards run on; only the player's feet and hands stand still.
# What is taken is "picked" in the save like any other loot, and shared in a joint raid (net_loot.gd). No electricity
# or damage yet: part_pulled() is where stage 2 (#847) adds them. Numbers, words, places: data/depot6/boxes.json.
# Model: fuse_box_set.gd. Test: test/fuse_box_test.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const WalkUpView := preload("res://scripts/walk_up_view.gd")
const CableRun := preload("res://scripts/cable_run.gd")
const BoxSet := preload("res://scripts/fuse_box_set.gd")
const Sfx := preload("res://scripts/sfx.gd")

# A takeable thing inside the box: the same face towards net_loot.gd as a floor pickup (pickup_item.gd).
class Part extends Node3D:
	var place_id := ""
	var spot_id := ""
	var item_id := ""
	var half := Vector2.ZERO
	var dropped := false
	var net_loot: Node = null   # tests only
	var box: Node3D

	func _ready() -> void:
		var loot := NetLoot.shared(self)
		if loot != null:
			loot.register(self)

	func net_take() -> bool:
		return box.took(self)

	func net_gone() -> void:
		box.gone(self)

var box_id := ""
var place_id := "depot"     # the travel id, as the other loot of the raid
var parts := {}             # spot id -> Part still in the box
var line := ""              # the last one-line answer (tests read it)

var _cfg: Dictionary
var _spec: Dictionary
var _view: WalkUpView
var _door: Node3D
var _it: InteractableScript
var _player: Node3D
var _controls: Array = []
var _pull: Part
var _pull_t := 0.0
var _sent := false          # the pulled thing is asked for; in a room the answer comes later
var _door_k := 0.0          # 0 = shut, 1 = open
var _health := 0.0
var _torch_energy := -1.0

# Every box of the data, snapped onto the wall colliders of the place.
static func add_all(place: Node3D, walls: Array) -> void:
	var cfg := GameData.load_data("depot6/boxes")
	for spec: Dictionary in cfg["BOXES"]:
		var b: Node3D = load("res://scripts/fuse_box.gd").new()
		b.name = "FuseBox_" + String(spec["id"])
		b.setup(cfg, spec, walls)
		place.add_child(b)

func setup(cfg: Dictionary, spec: Dictionary, walls: Array) -> void:
	_cfg = cfg
	_spec = spec
	box_id = String(spec["id"])
	var pos: Array = spec["pos"]
	var at := Vector3(pos[0], float(spec["h"]), pos[2])
	var normal := Vector3(0, 0, 1)
	var snapper: Node3D = CableRun.new()
	snapper.wall_boxes = walls
	var s: Dictionary = snapper.snap_to_wall(at.x, at.z, at.y, float(cfg["snapRadius"]), float(cfg["size"][0]))
	snapper.free()
	if s.is_empty():
		push_error("fuse box %s: no wall near %s" % [box_id, at])
	else:
		at = Vector3(s["x"], at.y, s["z"])
		normal = Vector3(s["nx"], 0.0, s["nz"])
	position = at
	basis = Basis(Vector3.UP.cross(normal), Vector3.UP, normal)

func _ready() -> void:
	var size := Vector3(_cfg["size"][0], _cfg["size"][1], _cfg["size"][2])
	var slots := []
	for e in _entries():
		slots.append([float(e["slot"][0]), float(e["slot"][1]), String(e["item"])])
	var model := BoxSet.build_model(size, slots, float(_cfg["drawRangeM"]), position.y, float(_cfg["wallDropM"]))
	add_child(model["node"])
	_door = model["door"]
	BoxSet.fittings(self, float(_cfg["drawRangeM"]))
	var gs := get_node("/root/GameState")
	for e in _entries():
		if not gs.is_picked(place_id, String(e["id"])):
			_add_part(e)

	var solid := StaticBody3D.new()
	solid.name = "Solid"
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	shape.position = Vector3(0, 0, size.z * 0.5)
	solid.add_child(shape)
	add_child(solid)
	_it = InteractableScript.new()
	_it.prompt_text = _cfg["words"]["prompt"]
	_it.hold_seconds = float(_cfg["openHoldSeconds"])
	_it.add_box(size + Vector3(0, 0, 0.1), Vector3(0, 0, size.z * 0.5 + 0.05))  # a bit proud of the solid, so the ray meets it first
	add_child(_it)
	_it.used.connect(open)
	_view = WalkUpView.new()
	add_child(_view)
	_view.setup(_cfg)
	_view.picked.connect(pick)
	_view.focus_changed.connect(func(_id: String) -> void: _say())
	_view.arrived.connect(_say)
	_view.left.connect(_release)

func _entries() -> Array:
	var ids: Array = _spec["items"]
	return (_cfg["depot"] as Array).filter(func(e: Dictionary) -> bool: return ids.has(e["id"]))

func _add_part(e: Dictionary) -> void:
	var made := BoxSet.part(String(e["item"]))
	var p := Part.new()
	p.box = self
	p.place_id = place_id
	p.spot_id = String(e["id"])
	p.item_id = String(e["item"])
	p.half = made["half"]
	p.position = Vector3(e["slot"][0], e["slot"][1], 0.01)
	p.add_child(made["node"])
	for m: MeshInstance3D in made["node"].find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = float(_cfg["drawRangeM"])
	add_child(p)
	parts[p.spot_id] = p

# net_loot.gd: a piece given back to the room lies in the box again.
func respawn_spot(spot_id: String) -> bool:
	for e in _entries():
		if String(e["id"]) == spot_id:
			if not parts.has(spot_id):
				_add_part(e)
				if _view.is_open():
					_controls.append(_control(parts[spot_id]))
			return true
	return false

func is_open() -> bool:
	return _view.is_open()

func _control(p: Part) -> Dictionary:
	return {"id": p.spot_id, "kind": "button", "at": to_global(p.position + Vector3(0, 0, 0.07)), "half": p.half}

# ---- in front of the box ----

func open() -> void:
	var player := get_parent().get_node_or_null("Player") as Node3D
	if player == null or _view.is_open() or _cuffed(player):
		return
	_player = player
	_health = _hp()
	_controls = []
	for p: Part in parts.values():
		_controls.append(_control(p))
	_hold_player(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var lamp := player.get_node_or_null("Head/Camera3D/Flashlight") as Light3D
	var was_lit := lamp != null and lamp.visible
	_view.enter(player, _controls, _controls[0]["id"] if not _controls.is_empty() else "")
	# The view hides the HUD: the noise and visibility bars and the eye stay, a guard may walk up behind you.
	for n: String in ["NoiseBar", "VisibilityBar", "StealthEye"]:
		var hud := player.get_node_or_null(n) as CanvasLayer
		if hud != null:
			hud.visible = true
	if was_lit:   # the guards' sight must still count the torch: lit but dark (the view brings its own beam)
		_torch_energy = lamp.light_energy
		lamp.light_energy = 0.0
		lamp.visible = true
	Sfx.play("hatch", float(_cfg["openVolume"]))
	_noise(_cfg["openNoise"])

# The same way as any noise of the player (player_stealth.gd): the noise bar and the guards' ears get it.
func _noise(n: Dictionary) -> void:
	var stealth: Variant = _player.get("stealth") if is_instance_valid(_player) else null
	if stealth != null:
		stealth.bump_noise(float(n["level"]), float(n["holdS"]))

func close(instant := false) -> void:
	if not _view.is_open():
		return
	if _pull != null:   # hands off: the thing stays where it was
		_drop_pull()
	line = ""
	_view.leave(instant)

func _drop_pull() -> void:
	_pull.position.z = 0.01
	_pull = null

func _release() -> void:
	_hold_player(false)
	if _torch_energy >= 0.0 and is_instance_valid(_player):
		var lamp := _player.get_node_or_null("Head/Camera3D/Flashlight") as Light3D
		if lamp != null:
			lamp.light_energy = _torch_energy
	_torch_energy = -1.0
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# Feet, hands and the E ray stand still; stealth, health and the world do not.
func _hold_player(held: bool) -> void:
	if not is_instance_valid(_player):
		return
	_player.set_physics_process(not held)
	_player.set_process_unhandled_input(not held)
	if held:
		_player.set("velocity", Vector3.ZERO)
	var interactor := _player.get_node_or_null("Interactor")
	if interactor != null:
		interactor.set_physics_process(not held)
		if held:
			interactor.call("_set_aimed", null)
			interactor.set("progress", 0.0)
	var throwing := _player.get_node_or_null("Throwing")
	if throwing != null:
		throwing.set_process(not held)

func _cuffed(player: Node) -> bool:
	return player.get("cuffs") != null and bool(player.cuffs.cuffed)

func _hp() -> float:
	var h: Variant = _player.get("health")
	return 0.0 if h == null else float(h.hp("legs")) + float(h.hp("arms"))

# ---- taking ----

func pick(id: String) -> void:
	if _pull != null or not parts.has(id):
		return
	var p: Part = parts[id]
	var gs := get_node("/root/GameState")
	if not gs.bag_fits(p.item_id):
		_refuse()
		return
	line = _cfg["words"]["pulling"]
	_pull = p
	_pull_t = 0.0
	_sent = false
	_say()

func _refuse() -> void:
	line = _cfg["words"]["tooHeavy"]
	Sfx.play("bagFull", float(GameData.load_data("raidSounds")["RAID_SOUNDS"]["ui"]["bagFullVolume"]))
	_say()

# Once per pulled thing: the rummaging is heard. Stage 2 (#847) adds the live wires and the burnt hand here.
func part_pulled(_spot_id: String, _item_id: String) -> void:
	_noise(_cfg["pullNoise"])

# The thing is mine (at once offline, or when the host of the room said so). False = the bag would not take it.
func took(p: Part) -> bool:
	var gs := get_node("/root/GameState")
	if not gs.bag_add(p.item_id):
		if _pull == p:
			_drop_pull()
		p.position.z = 0.01
		_refuse()
		return false
	var ui: Dictionary = GameData.load_data("raidSounds")["RAID_SOUNDS"]["ui"]
	Sfx.play("pickup", float(ui["pickupVolume"]))
	gs.mark_picked(place_id, p.spot_id)
	line = ""
	_remove(p)
	return true

# A friend was faster (or the host says it is gone).
func gone(p: Part) -> void:
	get_node("/root/GameState").mark_picked(place_id, p.spot_id)
	_remove(p)

func _remove(p: Part) -> void:
	if _pull == p:
		_pull = null
		line = ""
	parts.erase(p.spot_id)
	var at := -1
	for i in _controls.size():
		if _controls[i]["id"] == p.spot_id:
			at = i
	if at >= 0:
		_controls.remove_at(at)
	p.queue_free()
	if _view.screen != null and (_view.screen.focused == p.spot_id or _controls.is_empty()):
		_view.screen.focus(_controls[mini(maxi(at, 0), _controls.size() - 1)]["id"] if not _controls.is_empty() else "")
	_say()

func _say() -> void:
	if _view.caption == null:
		return
	var words: Dictionary = _cfg["words"]
	var head := ""
	var id: String = _view.screen.focused if _view.screen != null else ""
	if parts.has(id):
		head = String(GameData.load_data("items")["ITEMS"][parts[id].item_id]["name"])
	var body := line
	if body == "":
		body = words["empty"] if parts.is_empty() else ("" if head != "" else words["look"])
	_view.caption.write(head, body, words["foot"])

func _process(delta: float) -> void:
	var open_now := _view.screen != null and _view.screen.is_open()
	_door_k = move_toward(_door_k, 1.0 if open_now else 0.0, delta / float(_cfg["doorSeconds"]))
	_door.rotation.y = deg_to_rad(float(_cfg["doorAngle"])) * smoothstep(0.0, 1.0, _door_k)
	if not _view.is_open():
		return
	if not is_instance_valid(_player) or _cuffed(_player) or _hp() < _health:   # caught or hurt: back into your own head
		close(true)
		return
	if _pull != null:
		_pull_t += delta
		var k := minf(1.0, _pull_t / float(_cfg["pullSeconds"]))
		_pull.position.z = 0.01 + float(_cfg["pullOutM"]) * smoothstep(0.0, 1.0, k)
		if k >= 1.0 and not _sent:
			_sent = true
			var p := _pull
			part_pulled(p.spot_id, p.item_id)
			var loot := NetLoot.shared(p)
			if loot == null or not loot.ask(p):
				took(p)

# Keys the view did not want: Esc and E step back, everything else (Tab, throw, torch) stays quiet meanwhile.
func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not _view.is_open():
		return
	if k.pressed and not k.echo and (k.physical_keycode == KEY_ESCAPE or k.is_action_pressed("interact")):
		close()
	if k.pressed:
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if _view != null and _view.is_open():
		_release()
