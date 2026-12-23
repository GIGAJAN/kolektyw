# One workable car of the night car park (#862): E on its free side slides you under it, holding E or the mouse cuts the
# catalytic converter out (loud, sparks), and it goes into the bag. The node stands where the car stands (bonnet +z), so the
# numbers of cars.json are its own coordinates. Your body stays where it was: only the view goes under (catalytic_view.gd).
# Cut = "picked" in the save ("cat_<car>"), so it is back on the next game day like all raid loot (#909). Too heavy for
# the bag: it lies beside the car as any dropped piece. In a room two flags, kept by the host (net_loot.gd's switch
# messages): "somebody is under it" and "it is cut". Both are claims the host says yes or no to (#1035): you slide in at
# once and are pushed out if somebody was first; the converter is given only on his yes. Numbers, words:
# data/carpark/cut.json. Tests: test/catalytic_test.gd, test/net_car_test.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const View := preload("res://scripts/catalytic_view.gd")
const SackItems := preload("res://scripts/bag_sack_items.gd")
const Snd := preload("res://scripts/catalytic_sound.gd")
const ScrapCart := preload("res://scripts/scrap_cart.gd")
const MenuKeys := preload("res://scripts/menu_keys.gd")
const Sfx := preload("res://scripts/sfx.gd")

const ITEM := "catalytic_converter"
const HUD_KEPT := ["NoiseBar", "VisibilityBar", "StealthEye"]  # someone may walk up: these stay (as at the fuse box)

# A yes / no of this car that the host of a room keeps and tells everybody (net_loot.gd register_lever / set_lever).
class Flag extends Node:
	var place_id := ""
	var box_id := ""
	var raised := false
	var car: Node3D

	func set_live(on: bool) -> void:   # their "live" is our "not raised"
		raised = not on
		car.refresh()

	func answer(ok: bool) -> void:   # the host's yes / no to my claim
		car.answered(self, ok)

var place_id := "carpark"
var car_id := ""
var spot_id := ""
var progress := 0.0        # share of the cut done, 0..1; letting go or sliding out keeps it
var tool_id := ""          # what you cut with now ("hacksaw" / "angle_grinder", cut.json)
var state := "idle"        # "idle", "in", "under", "out"
var cutting := false
var cut_done := false
var net_loot: Node = null  # tests only
var view: View

var _cfg: Dictionary
var _side := 1.0
var _half := 0.8
var _cat := Vector3.ZERO
var _it: InteractableScript
var _mesh: MeshInstance3D  # this car in the baked look
var _whole: Mesh
var _stubs: Node3D
var _taken: Flag
var _cut: Flag
var _asked := false        # in a room: the cut is done, waiting to hear whose converter it is
var _player: Node3D
var _eyes: Camera3D
var _k := 0.0
var _armed := false        # the E that slid you in must be let go before it cuts
var _hp_in := 0.0
var _was := {}             # what to give back on the way out
var _hidden: Array[CanvasLayer] = []
var _grind: AudioStreamPlayer3D
var _had_tool := false
var _jacked := false       # the jack is under this car now
var _line := ""

# Every car of the list marked "work" (data/carpark/site.json).
static func add_all(place: Node3D, cars: Array) -> void:
	var sizes := GameData.load_data("carpark/cars")
	for c: Dictionary in cars:
		if not c.has("work"):
			continue
		var car: Node3D = load("res://scripts/catalytic_car.gd").new()
		car.setup(c, sizes[c["id"]])
		place.add_child(car)

func setup(c: Dictionary, size: Dictionary) -> void:
	_cfg = GameData.load_data("carpark/cut")
	car_id = String(c["id"])
	spot_id = "cat_" + car_id
	name = "Cat_" + car_id
	_side = float(c["work"]["side"])
	_half = float(size["size"][0]) * 0.5
	_cat = Vector3(size["cat"][0], size["cat"][1], size["cat"][2])
	position = Vector3(c["at"][0], 0, c["at"][1])
	rotation_degrees.y = float(c["ry"])

func _ready() -> void:
	_mesh = get_parent().get_node_or_null("Look/" + car_id.to_pascal_case()) as MeshInstance3D
	_whole = _mesh.mesh if _mesh != null else null
	_it = InteractableScript.new()
	_it.add_box(Vector3(0.16, 1.1, 1.5), Vector3(_side * (_half + 0.06), 0.65, _cat.z))
	add_child(_it)
	_it.used.connect(slide_in)
	_taken = _flag("_taken")
	_cut = _flag("_cut")
	var loot := NetLoot.shared(self)
	if loot != null:
		loot.register_lever(_taken)
		loot.register_lever(_cut)
	refresh()

func _flag(suffix: String) -> Flag:
	var f := Flag.new()
	f.place_id = place_id
	f.box_id = spot_id + suffix
	f.car = self
	add_child(f)
	return f

# The look and the prompt follow what the save (and the room) says.
func refresh() -> void:
	if _it == null:
		return
	var gs := get_node("/root/GameState")
	if _cut.raised and not gs.is_picked(place_id, spot_id):
		gs.mark_picked(place_id, spot_id)
	var done: bool = gs.is_picked(place_id, spot_id)
	var words: Dictionary = _cfg["words"]
	_had_tool = _has_tool()
	_it.prompt_text = words["done"] if done else (words["busy"] if _taken.raised else (words["prompt"] if _had_tool else words["need"]))
	if done != cut_done:
		cut_done = done
		progress = 1.0 if done else 0.0
		_show_cut(done)

# Without the converter: the car's own mesh minus the triangles inside its box, and two torn pipe ends where it hung.
func _show_cut(on: bool) -> void:
	if _stubs != null:
		_stubs.queue_free()
		_stubs = null
	if _mesh == null:
		return
	_mesh.mesh = _whole
	if not on:
		return
	var arrays := _whole.surface_get_arrays(0)
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tri: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var to_car := global_transform.affine_inverse() * _mesh.global_transform
	var box := Vector3(_cfg["remove"][0], _cfg["remove"][1], _cfg["remove"][2])
	var kept := PackedInt32Array()
	for i in range(0, tri.size(), 3):
		var d := (to_car * ((pos[tri[i]] + pos[tri[i + 1]] + pos[tri[i + 2]]) / 3.0) - _cat).abs()
		if d.x > box.x or d.y > box.y or d.z > box.z:
			kept.append_array([tri[i], tri[i + 1], tri[i + 2]])
	arrays[Mesh.ARRAY_INDEX] = kept
	var open := ArrayMesh.new()
	open.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh.mesh = open
	_stubs = Node3D.new()
	_stubs.name = "Stubs"
	add_child(_stubs)
	for s: float in [-1.0, 1.0]:
		var m := MeshInstance3D.new()
		m.mesh = SackItems.mesh_of("cat_stub")
		m.material_override = SackItems.material()
		m.position = _cat + Vector3(0, 0, s * float(_cfg["stubM"]))
		m.rotation.y = 0.0 if s > 0.0 else PI
		_stubs.add_child(m)

# ---- tools (#864): bought at the kiosk, kept in the save ----

func _owns(id: String) -> bool:
	return (get_node("/root/GameState").state["tools"] as Array).has(id)

func _has_tool() -> bool:
	return (_cfg["tools"] as Dictionary).keys().any(_owns)

# The grinder, unless you hold crouch as you start: then the quiet hacksaw (if you have one).
func _pick_tool() -> String:
	if _owns("angle_grinder") and not (_owns("hacksaw") and Input.is_action_pressed("crouch_hold")):
		return "angle_grinder"
	return "hacksaw"

# The car goes up a few centimetres (looks only: nothing collides with the mesh).
func _lift(m: float) -> void:
	if _mesh != null:
		_mesh.position.y += m - float(_mesh.get_meta("lift", 0.0))
		_mesh.set_meta("lift", m)
	if _stubs != null:
		_stubs.position.y = m

# ---- sliding in and out ----

# The fixed pose under the car, in the world.
func under_pose() -> Transform3D:
	var eye := to_global(Vector3(_side * (_half - float(_cfg["inM"])), float(_cfg["eyeM"]), _cat.z + float(_cfg["alongM"])))
	return Transform3D(Basis.IDENTITY, eye).looking_at(to_global(_cat), Vector3.UP)

func slide_in() -> void:
	var player := get_parent().get_node_or_null("Player") as Node3D
	if state != "idle" or cut_done or _taken.raised or not _has_tool() or player == null or _cuffed(player) or player.get("stealth") == null:
		return
	_player = player
	_eyes = get_viewport().get_camera_3d()
	if _eyes == null:
		return
	state = "in"
	_k = 0.0
	_armed = false
	_line = ""
	_jacked = _owns("jack")
	if _jacked and Sfx.available():
		var jack := Snd.player(self, "jack", float(_cfg["jack"]["volume"]))
		jack.position = _cat
		jack.finished.connect(jack.queue_free)
		jack.play()
	_hp_in = _hp()
	var under := under_pose()
	var low := to_global(Vector3(_side * (_half + float(_cfg["outM"])), float(_cfg["eyeM"]) + 0.06, _cat.z + float(_cfg["alongM"])))
	view = View.new()
	add_child(view)
	view.setup(_cfg, _eyes, Transform3D(Basis.IDENTITY, low).looking_at(under.origin + Vector3.UP * 0.02, Vector3.UP), under, _cut_point())
	_hold_player()
	_net_set(_taken, true)

func _cut_point() -> Vector3:
	return to_global(_cat + Vector3(0, -0.03, -0.25))   # the pipe on your side of the can

# S or Esc: back out the way you came.
func slide_out() -> void:
	if state == "in" or state == "under":
		state = "out"
		_stop_cutting()
		view.caption.visible = false

# Feet, hands, the E ray and the arms stand still; you lie flat for those who look (crouched, and mostly hidden).
func _hold_player() -> void:
	_was = {"crouch": _player.get("_crouch_toggle"), "physics": _player.is_physics_processing(), "lamp": false, "energy": 0.0}
	_player.set_physics_process(false)
	_player.set("velocity", Vector3.ZERO)
	_player.set("_crouch_toggle", true)
	_player.stealth.cover = float(_cfg["jack"]["cover"] if _jacked else _cfg["cover"])
	var interactor := _player.get_node_or_null("Interactor")
	if interactor != null:
		interactor.set_physics_process(false)
		interactor.call("_set_aimed", null)
		interactor.set("progress", 0.0)
	var throwing := _player.get_node_or_null("Throwing")
	if throwing != null:
		throwing.set_process(false)
	_player.call("show_arms", false)
	var lamp := _player.get_node_or_null("Head/Camera3D/Flashlight") as Light3D
	if lamp != null:  # lit for those who look (the view brings its own beam): lying under a car you do have it on
		_was["lamp"] = lamp.visible
		_was["energy"] = lamp.light_energy
		lamp.visible = true
		lamp.light_energy = 0.0
	for l: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if l.visible and l.layer >= 2 and l.layer <= 4 and not is_ancestor_of(l) and not HUD_KEPT.has(String(l.name)):
			l.visible = false
			_hidden.append(l)

func _release() -> void:
	_stop_cutting()
	_lift(0.0)
	_jacked = false
	for l in _hidden:
		if is_instance_valid(l):
			l.visible = true
	_hidden.clear()
	if is_instance_valid(_eyes):
		_eyes.make_current()
	if is_instance_valid(_player):
		_player.set_physics_process(_was["physics"])
		_player.set("_crouch_toggle", _was["crouch"])
		_player.stealth.cover = 1.0
		var interactor := _player.get_node_or_null("Interactor")
		if interactor != null:
			interactor.set_physics_process(true)
		var throwing := _player.get_node_or_null("Throwing")
		if throwing != null:
			throwing.set_process(true)
		_player.call("show_arms", true)
		var lamp := _player.get_node_or_null("Head/Camera3D/Flashlight") as Light3D
		if lamp != null:
			lamp.visible = _was["lamp"]
			lamp.light_energy = _was["energy"]
	if view != null:
		view.queue_free()
		view = null
	state = "idle"
	_net_set(_taken, false)

# Only a room has flags: the host passes them back to every floor, mine too. Alone the save says all.
func _net_set(flag: Flag, raised: bool) -> void:
	var loot := NetLoot.shared(self)
	if loot != null:
		loot.set_lever(flag, not raised)

# Caught, knocked out, hurt, the raid ending: whatever takes you, you are out at once.
func _forced_out() -> bool:
	if not is_instance_valid(_player) or _player.process_mode == Node.PROCESS_MODE_DISABLED or _cuffed(_player) or _hp() < _hp_in:
		return true
	var places := get_node_or_null("/root/Places")
	var run := get_parent().get_node_or_null("RaidRun")
	return (places != null and places.fading) or (run != null and run.get("_leaving") == true)

func _cuffed(player: Node) -> bool:
	return player.get("cuffs") != null and bool(player.cuffs.cuffed)

func _hp() -> float:
	var h: Variant = _player.get("health")
	return 0.0 if h == null else float(h.hp("legs")) + float(h.hp("arms"))

# ---- under it ----

func _process(delta: float) -> void:
	if state == "idle":
		if cut_done != get_node("/root/GameState").is_picked(place_id, spot_id) or _had_tool != _has_tool():
			refresh()  # a new game day (it hangs there again) or a tool came or went
		return
	if _forced_out():
		_release()
		return
	if state == "out":
		_k = move_toward(_k, 0.0, delta / float(_cfg["outS"]))
		view.place(_k)
		if _jacked:
			_lift(float(_cfg["jack"]["liftM"]) * _k)
		if _k <= 0.0:
			_release()
		return
	if state == "in":
		var in_s := float(_cfg["inS"]) + (float(_cfg["jack"]["extraInS"]) if _jacked else 0.0)
		_k = move_toward(_k, 1.0, delta / in_s)
		view.place(_k)
		if _jacked:
			_lift(float(_cfg["jack"]["liftM"]) * minf(1.0, _k * 2.0))
		if _k < 1.0:
			return
		state = "under"
	var pressing := Input.is_action_pressed("interact") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	_armed = _armed or not pressing
	if pressing and _armed and not cut_done and not _asked:
		_cut_on(delta)
	else:
		_stop_cutting()
	_say()

func _cut_on(delta: float) -> void:
	if not cutting:
		cutting = true
		tool_id = _pick_tool()
		var t: Dictionary = _cfg["tools"][tool_id]
		view.sparks_on = true
		view.sparks_count = int(t["sparks"])
		_grind = Snd.player(self, String(t["sound"]), float(_cfg["cutVolume"]))
		_grind.position = _cat
		if Sfx.available():
			_grind.play()
	var tool: Dictionary = _cfg["tools"][tool_id]
	_player.stealth.bump_noise(float(tool["noise"]), float(_cfg["noiseHoldS"]))  # heard like any noise of yours
	progress = minf(1.0, progress + delta / float(tool["cutS"]))
	if progress >= 1.0 - 0.00001:
		_finish()

func _stop_cutting() -> void:
	if not cutting:
		return
	cutting = false
	if view != null:
		view.sparks_on = false
	if _grind != null:
		_grind.queue_free()
		_grind = null

func _finish() -> void:
	_stop_cutting()
	if NetLoot.shared(self) != null:
		_asked = true   # one car, one converter: the host says whose (#1035)
		_net_set(_cut, true)
		return
	_collect()

func answered(flag: Flag, ok: bool) -> void:
	if flag == _taken:
		if not ok:
			slide_out()   # somebody was under it first
	elif _asked:
		_asked = false
		if ok:
			_collect()
		else:
			get_node("/root/GameState").mark_picked(place_id, spot_id)
			refresh()

# It is out: into the bag (or onto a cart at hand), else beside the car.
func _collect() -> void:
	var gs := get_node("/root/GameState")
	var cart := ScrapCart.reachable(self)
	var on_cart: bool = cart != null and not gs.bag_fits(ITEM) and cart.add_item(ITEM)
	if on_cart:
		cart.tell_loaded(ITEM)
	var bagged: bool = on_cart or gs.bag_add(ITEM)
	gs.mark_picked(place_id, spot_id)
	if not bagged:
		_leave_beside()
	if Sfx.available():
		var clunk := Snd.player(self, "clunk", float(_cfg["clunkVolume"]))
		clunk.position = _cat
		clunk.finished.connect(clunk.queue_free)
		clunk.play()
	_line = _cfg["words"]["got" if bagged else "heavy"]
	refresh()

func _leave_beside() -> void:
	var spawner := get_parent().get_node_or_null("Pickups")
	if spawner == null:
		return
	var gs := get_node("/root/GameState")
	var at := to_global(Vector3(_side * (_half + float(_cfg["dropOutM"])), 0.0, _cat.z))
	var dropped: Dictionary = gs.state["dropped"]
	if not dropped.has(place_id):
		dropped[place_id] = []
	var n := 0
	for e: Dictionary in dropped[place_id]:  # the next free "d<number>", as GameState.bag_drop counts
		n = maxi(n, int(String(e["uid"]).substr(1)))
	var entry := {"uid": "d%d" % (n + 1), "item": ITEM, "pos": [at.x, at.y, at.z]}
	(dropped[place_id] as Array).append(entry)
	spawner.spawn_dropped(entry)

func _say() -> void:
	var words: Dictionary = _cfg["words"]
	var body := _line
	if body == "":
		if cut_done:
			body = words["empty"]
		elif progress > 0.0:
			body = String(words["cutting" if cutting else "paused"]) % int(100.0 * progress)
		elif _owns("hacksaw") and _owns("angle_grinder"):
			body = String(words["startBoth"]) % MenuKeys.key_name("crouch_hold")
		else:
			body = words["start"]
	view.say(words["head"], body, words["footDone" if cut_done else "foot"])

# While you are under it the keys and the mouse are this thing's: no looking round, no torch switch, no bag.
func _input(event: InputEvent) -> void:
	if state == "idle":
		return
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and (k.physical_keycode == KEY_ESCAPE or k.is_action_pressed("move_back")):
		slide_out()
	if (k != null and k.pressed) or event is InputEventMouse:
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if state != "idle":
		_release()
