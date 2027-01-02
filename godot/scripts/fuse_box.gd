# An electrical box on a wall of depot 6 (#846, first stage of #845). Look at it and hold E: the camera walks up
# (walk_up_view.gd), the door swings open, the torch is the cursor, and a click or Enter pulls a thing out into the bag if it
# fits by weight. Opening and pulling make noise the guards hear. The game is NOT paused: the raid clock and the guards run on; only the player's feet and hands stand still.
# What is taken is "picked" in the save like any other loot, and shared in a joint raid (net_loot.gd).
# Stage 2 (#847): while the main switch is up the parts marked "live" bite. A quick click on one may shock (spark, crack,
# burnt arms, the part stays); holding it is safe and slow; the switch makes them all safe but goes off with a clunk. The
# switch is up again each time the place is built (a new raid). Numbers, words, places: data/depot6/boxes.json.
# Stage 3 (#848): tools of the room (state "tools"): screwdriver = half the work time, pliers = the box's "more" things too,
# insulated gloves = no shock. A box with no live part is dead: switch down, no hum.
# The voltage tester (#1288) is what tells the live parts apart: with it the E prompt warns of a box under voltage and the
# live parts are tagged; without it (and without gloves), switch up, every part reads the same until you touch it.
# Model: fuse_box_set.gd. Test: test/fuse_box_test.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const WalkUpView := preload("res://scripts/walk_up_view.gd")
const CableRun := preload("res://scripts/cable_run.gd")
const BoxSet := preload("res://scripts/fuse_box_set.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Zap := preload("res://scripts/fuse_box_sound.gd")

const SWITCH := "main_switch"   # its control id in front of the box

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
var live := true            # the main switch is up
var hum_on := false         # the live box buzzes (tests read it: nothing sounds in --headless)
var _wired := false         # has a live part at all; a dead box never warns, whatever its switch says
var rng := RandomNumberGenerator.new()   # the shock's luck; a test seeds it
var net_loot: Node = null   # tests only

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
var _holding := false       # a live part is in your fingers: not yet known if it was a click or a steady hold
var _said_tools: Array = []
var _arm: Node3D
var _lamp: MeshInstance3D
var _hum: AudioStreamPlayer3D
var _spark: Node3D
var _spark_left := 0        # drawn frames
var _jolt_t := 0.0

# Every box of the data, snapped onto the wall colliders of the place.
static func add_all(place: Node3D, walls: Array, cfg: Dictionary) -> void:  # cfg: boxes.json with the day's roll (loot_roll.gd)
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
	_wired = _listed(_spec["items"]).any(func(e: Dictionary) -> bool: return bool(e.get("live", false)))
	live = _wired

func _ready() -> void:
	var size := Vector3(_cfg["size"][0], _cfg["size"][1], _cfg["size"][2])
	var slots := []
	for e in _listed(_spec["items"] + _spec.get("more", [])):   # a patch on the back board for the pliers' things too
		slots.append([float(e["slot"][0]), float(e["slot"][1]), String(e["item"])])
	var model := BoxSet.build_model(size, slots, float(_cfg["drawRangeM"]), position.y, float(_cfg["wallDropM"]))
	add_child(model["node"])
	_door = model["door"]
	BoxSet.fittings(self, float(_cfg["drawRangeM"]))
	var power: Dictionary = _cfg["power"]
	var sw: Array = power["switchSlot"]
	var made := BoxSet.main_switch(self, Vector3(sw[0], sw[1], 0.0), float(_cfg["drawRangeM"]))
	_arm = made["arm"]
	_lamp = made["lamp"]
	_show_power()
	_arm.rotation.x = _arm_angle()
	rng.randomize()
	_add_missing()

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
	_it.prompt_text = _prompt()
	_it.hold_seconds = _work(float(_cfg["openHoldSeconds"]))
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
	var loot := NetLoot.shared(self)
	if loot != null:
		loot.register_lever(self)

# What is in this box for this room: its "items", and with pliers as many of "more" as make up the bigger haul.
func _entries() -> Array:
	var ids: Array = _spec["items"].duplicate()
	if _has_tool("pliers"):
		var extra := roundi(ids.size() * float(_cfg["tools"]["pliersYield"])) - ids.size()
		ids.append_array((_spec.get("more", []) as Array).slice(0, extra))
	return _listed(ids)

func _listed(ids: Array) -> Array:
	return (_cfg["depot"] as Array).filter(func(e: Dictionary) -> bool: return ids.has(e["id"]))

# What has not been taken yet lies in the box (also after pliers have arrived from the room).
func _add_missing() -> void:
	var gs := get_node("/root/GameState")
	for e in _entries():
		var id := String(e["id"])
		if not parts.has(id) and not gs.is_picked(place_id, id):
			_add_part(e)

# ---- tools (#848) ----

func _has_tool(what: String) -> bool:
	return (get_node("/root/GameState").state["tools"] as Array).has(String(_cfg["tools"][what]))

# Seconds of any work on the box, halved by the screwdriver.
func _work(seconds: float) -> float:
	return seconds * (float(_cfg["tools"]["screwdriverTime"]) if _has_tool("screwdriver") else 1.0)

# A live part that would bite bare hands.
func bites(spot_id: String) -> bool:
	return hot(spot_id) and not _has_tool("gloves")

# The switch is up and nothing tells you which part bites: no tester, no gloves (#1288).
func _blind() -> bool:
	return live and not _has_tool("tester") and not _has_tool("gloves")

# The E prompt outside: only the tester lights up before the door is open.
func _prompt() -> String:
	return String(_cfg["words"]["promptLive" if live and _wired and _has_tool("tester") else "prompt"])

# The one line under the box that says what would help. Blind, it must not give a live part away.
func _hint(id: String) -> String:
	var words: Dictionary = _cfg["words"]
	if parts.has(id) and _blind():
		return words["needTester"]
	if bites(id) and _has_tool("tester"):
		return words["needGloves"]
	if not _has_tool("screwdriver"):
		return words["needScrewdriver"]
	return "" if _has_tool("pliers") else String(words["needPliers"])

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
	if not (_spec["items"] + _spec.get("more", [])).has(spot_id):
		return false
	for e in _entries():
		if String(e["id"]) == spot_id:
			if not parts.has(spot_id):
				_add_part(e)
				if _view.is_open():
					_controls.insert(maxi(0, _controls.size() - 1), _control(parts[spot_id]))   # the switch stays last
	return true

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
	_add_missing()
	_controls = []
	for p: Part in parts.values():
		_controls.append(_control(p))
	var first: String = _controls[0]["id"] if not _controls.is_empty() else ""   # never the switch: Enter must not clunk by itself
	var power: Dictionary = _cfg["power"]
	var sw: Array = power["switchSlot"]
	var sh: Array = power["switchHalf"]
	_controls.append({"id": SWITCH, "kind": "button", "at": to_global(Vector3(sw[0], sw[1], 0.1)), "half": Vector2(sh[0], sh[1])})
	_hold_player(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var lamp := player.get_node_or_null("Head/Camera3D/Flashlight") as Light3D
	var was_lit := lamp != null and lamp.visible
	_view.enter(player, _controls, first)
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
	_still()
	_view.leave(instant)

func _drop_pull() -> void:
	_pull.position.z = 0.01
	_pull = null
	_holding = false

# The camera back where the view puts it (a jolt may be half way).
func _still() -> void:
	_jolt_t = 0.0
	_view.position = Vector3.ZERO

func _release() -> void:
	_still()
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
	if _pull != null:
		return
	if id == SWITCH:
		throw_switch()
		return
	if not parts.has(id):
		return
	var p: Part = parts[id]
	var gs := get_node("/root/GameState")
	if not gs.bag_fits(p.item_id):
		_refuse()
		return
	_holding = bites(p.spot_id)
	line = _cfg["words"]["holding" if _holding else "pulling"]
	_pull = p
	_pull_t = 0.0
	_sent = false
	_say()

func _refuse() -> void:
	line = _cfg["words"]["tooHeavy"]
	Sfx.play("bagFull", float(GameData.load_data("raidSounds")["RAID_SOUNDS"]["ui"]["bagFullVolume"]))
	_say()

# ---- electricity (#847) ----

# Under voltage right now: marked live in the data, and the main switch is up.
func hot(spot_id: String) -> bool:
	return live and _entries().any(func(e: Dictionary) -> bool: return String(e["id"]) == spot_id and bool(e.get("live", false)))

# Seconds a live part takes by hand, the steady way: hurt arms shake, so longer.
func careful_seconds() -> float:
	var power: Dictionary = _cfg["power"]
	var h: Variant = _player.get("health") if is_instance_valid(_player) else null
	var level: int = 0 if h == null else int(h.level("arms"))
	return _work(float(power["carefulSeconds"])) * float((power["armsSlow"] as Array)[level])

# The hand on the switch: heard by the guards from your spot, and the same for everybody in the room.
func throw_switch() -> void:
	var on := not live
	set_live(on)
	_noise(_cfg["power"]["leverNoise"])
	var loot := NetLoot.shared(self)
	if loot != null:
		loot.set_lever(self, on)

# Up or down, mine or a friend's (net_loot.gd): the lever, the lamp, the buzz and the clunk.
func set_live(on: bool) -> void:
	if on == live:
		return
	live = on
	_show_power()
	Zap.play_at(self, "leverOn" if on else "leverOff", float(_cfg["power"]["leverVolume"]))
	_say()

func _show_power() -> void:
	var power: Dictionary = _cfg["power"]
	_lamp.material_override = BoxSet.glow(Palette.BRICK if live else Palette.GUARD_BELT)
	hum_on = live
	if _hum != null:
		_hum.queue_free()
		_hum = null
	if live:
		_hum = Zap.hum(self, float(power["humVolume"]), float(power["humRangeM"]))

func _arm_angle() -> float:   # up = live
	return deg_to_rad(float(_cfg["power"]["leverDeg"])) * (-1.0 if live else 1.0)

# Still pressing on it: the mouse button or Enter (world_screen.gd only tells us the press).
func _pressing() -> bool:
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_action_pressed("ui_accept")

# A live part between your fingers: a short click snatches at it, a steady hold works it out, anything else lets go.
func _hold_live(delta: float) -> void:
	var power: Dictionary = _cfg["power"]
	_pull_t += delta
	if _view.screen == null or _view.screen.focused != _pull.spot_id:   # the hand moved off
		_let_go()
	elif not _pressing():
		if _pull_t > float(power["tapSeconds"]):
			_let_go()
		elif bites(_pull.spot_id) and rng.randf() < float(power["shockChance"]):   # (a friend may just have thrown the switch)
			_shock()
		else:   # lucky: it comes out as any other part
			_holding = false
			_pull_t = 0.0
			line = _cfg["words"]["pulling"]
			_say()
	else:
		var k := minf(1.0, _pull_t / careful_seconds())
		_pull.position.z = 0.01 + float(_cfg["pullOutM"]) * k
		if k >= 1.0:
			_holding = false
			_hand_over()

func _let_go() -> void:
	_drop_pull()
	line = ""
	_say()

func _shock() -> void:
	var power: Dictionary = _cfg["power"]
	var at := Vector3(_pull.position.x, _pull.position.y, 0.0)
	_drop_pull()
	_end_spark()
	_spark = BoxSet.spark(at, float(power["flashEnergy"]), float(power["flashRangeM"]))
	add_child(_spark)
	_spark_left = int(power["flashFrames"])
	_jolt_t = float(power["joltSeconds"])
	Zap.play_at(self, "crack", float(power["crackVolume"]))
	_noise(power["shockNoise"])
	var h: Variant = _player.get("health") if is_instance_valid(_player) else null
	if h != null:
		h.burn("arms", float(power["shockDamage"]), _cfg["words"]["shock"])
	_health = _hp()   # this hurt is the box's own: it does not throw you out of it
	line = ""
	_say()
	if _health <= 0.0:   # nothing left of you: the knock-out takes over
		close(true)

func _end_spark() -> void:
	if _spark != null:
		_spark.queue_free()
		_spark = null

# Once per pulled thing: the rummaging is heard.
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
		_holding = false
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
		var left := _controls.filter(func(c: Dictionary) -> bool: return c["id"] != SWITCH)
		_view.screen.focus(left[mini(maxi(at, 0), left.size() - 1)]["id"] if not left.is_empty() else "")
	_say()

# A friend's tool arriving mid-raid changes what you can tell while you look.
func _say_if_changed() -> void:
	var now := [_has_tool("tester"), _has_tool("gloves"), _has_tool("screwdriver"), _has_tool("pliers")]
	if now != _said_tools:
		_said_tools = now
		_say()

func _say() -> void:
	if _view.caption == null:
		return
	var words: Dictionary = _cfg["words"]
	var head := ""
	var foot := "foot"
	var id: String = _view.screen.focused if _view.screen != null else ""
	if parts.has(id):
		head = String(GameData.load_data("items")["ITEMS"][parts[id].item_id]["name"])
		if _blind():   # the same footer on all, so snatch or careful hold is still yours to choose
			foot = "footLive"
		elif hot(id) and _has_tool("tester"):
			head = String(words["liveTag"]) % head
			if bites(id):
				foot = "footLive"
	elif id == SWITCH:
		head = words["switch"]
		foot = "footSwitch"
	var body := line
	if body == "":
		body = words["empty"] if parts.is_empty() else (_hint(id) if head != "" else words["look"])
	_view.caption.write(head, body, words[foot])

func _process(delta: float) -> void:
	_it.hold_seconds = _work(float(_cfg["openHoldSeconds"]))   # a room's tools may arrive after the floor is built
	_it.prompt_text = _prompt()
	_say_if_changed()
	var open_now := _view.screen != null and _view.screen.is_open()
	_door_k = move_toward(_door_k, 1.0 if open_now else 0.0, delta / float(_cfg["doorSeconds"]))
	_door.rotation.y = deg_to_rad(float(_cfg["doorAngle"])) * smoothstep(0.0, 1.0, _door_k)
	var power: Dictionary = _cfg["power"]
	_arm.rotation.x = move_toward(_arm.rotation.x, _arm_angle(), delta * 2.0 * deg_to_rad(float(power["leverDeg"])) / float(power["leverSeconds"]))
	if _spark != null:
		_spark_left -= 1
		if _spark_left <= 0:
			_end_spark()
		else:   # the flash cools from white-blue to flashlight yellow
			(_spark.get_node("Light") as Light3D).light_color = Palette.FLASHLIGHT.lerp(Palette.DAYLIGHT_COLD, float(_spark_left) / float(power["flashFrames"]))
	if _jolt_t > 0.0:   # the head snaps back from the box and eases in again
		_jolt_t = maxf(0.0, _jolt_t - delta)
		_view.position = Vector3(0, 0, float(power["joltM"]) * sin(PI * sqrt(1.0 - _jolt_t / float(power["joltSeconds"])))) if _jolt_t > 0.0 else Vector3.ZERO
	if not _view.is_open():
		return
	if not is_instance_valid(_player) or _cuffed(_player) or _hp() < _health:   # caught or hurt: back into your own head
		close(true)
		return
	if _pull != null:
		if _holding:
			_hold_live(delta)
			return
		_pull_t += delta
		var k := minf(1.0, _pull_t / _work(float(_cfg["pullSeconds"])))
		if not _sent:   # once sent it is all the way out, however it got there
			_pull.position.z = 0.01 + float(_cfg["pullOutM"]) * smoothstep(0.0, 1.0, k)
		if k >= 1.0 and not _sent:
			_hand_over()

# The part is out: heard, and it is mine unless the host of the room says otherwise.
func _hand_over() -> void:
	_sent = true
	_pull_t = maxf(_pull_t, _work(float(_cfg["pullSeconds"])))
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
