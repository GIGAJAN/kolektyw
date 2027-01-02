# The militia raid on the cellar (port of src/cellar/policeRaid.js; rules in heat_logic.gd). When state["policeDue"] is set
# and the cellar is running, the game freezes: three knocks, a shout, the door bursts, three crude grey-green officers walk
# in sweeping flashlights, then HeatLogic.carry_out_raid takes the stuff, one of them throws the protocol on the floor and they
# walk out over it; your view bends down to read it (raid_protocol.gd; Esc / E puts it down and the game goes on, #683).
# Also hangs up the signs of Heat (heat_signs.gd) when the baked cellar has none.
# Timings: data/police.json "POLICE_SCENE". Boxes only, faceless, no violence. Sounds are synthesised here (no files).
# Baked by tools/bake_place.gd (place_setup.json "stations" -> "police"). Tests call begin() and tick(dt) by hand.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const HeatLogic := preload("res://scripts/heat_logic.gd")
const HeatSigns := preload("res://scripts/heat_signs.gd")
const Protocol := preload("res://scripts/raid_protocol.gd")
const Caption := preload("res://scripts/world_caption.gd")
const PlacesScript := preload("res://scripts/places.gd")  # home_id
const LYING := "raidProtocol"  # GameState key while the protocol lies there: lost on quitting the game, on purpose

@export var door_pos := Vector3(4.19, 0.0, 1.6)  # the door the militia breaks: the den door (place_setup.json "stations")
# The big cellar (#659) has more rooms than the one the raid plays in: a player further than watch_radius from watch_spot
# (in the corridor, a cage, the heat node) is put on watch_spot when the raid starts. Radius 0 = leave the player alone.
@export var watch_spot := Vector3.ZERO
@export var watch_radius := 0.0
# Another place (the allotments, #835, set by plots_heat.gd before the node is in the tree). The defaults are the cellar's.
var place_id := ""          # "" = the cellar; else the raid starts only when this place is home (#826) and you are in it
var face := -PI / 2.0       # where you turn to (the player's yaw)
var start_in := 0.9         # where the officers appear, metres from door_pos along +x
var out_to := 1.1           # and where they are gone again
var splinters := true       # a wooden door gives way; a gate on a chain does not
var sound_as := {}          # other sounds for "knock", "bang", "steps"
var protocol_at := {}       # where the protocol is left instead: {"at": [x, z] on the site, "yaw", "seen_m"}; nothing is thrown
var left_say := ""          # with protocol_at: said when they are gone; you walk there and read it yourself

var running := false
var phase := 0  # 0 knocking, 1 door gone and officers walking in, 2 the protocol: thrown, then read
var report: Dictionary = {}  # what carry_out_raid took (for the test)
var _gs: Node
var _s: Dictionary
var _t := 0.0
var _knocked := 0
var _shouted := false
var _murmured := false
var _step_clock := 0.0
var _layer: CanvasLayer
var _root: Control
var _caption: Caption
var protocol: Protocol
var signs: Node3D          # heat_signs.gd
var _leaving := -1.0       # seconds since the officers turned to go
var _clock_was := -1.0
var _stage: Node3D
var _officers: Array = []
var _planks: Node3D
var _flash: OmniLight3D
var _audio: AudioStreamPlayer3D
var _sounds := {}
var _was_hud_visible := true
var _stops := [Vector2(-2.6, -0.2), Vector2(-1.8, -1.6), Vector2(-2.0, 1.3)]  # where each officer ends up, as (x, z) steps from the door (policeRaid.js spots)

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # the scene is animated per drawn frame (#701)
	process_mode = Node.PROCESS_MODE_ALWAYS  # runs while the game is frozen for the scene
	_gs = get_node("/root/GameState")
	_s = GameData.load_data("police")["POLICE_SCENE"]
	_layer = CanvasLayer.new()
	_layer.layer = 41
	add_child(_layer)
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = Acoustics.world_bus()
	_audio.position = door_pos + Vector3(0, 1.2, 0)
	_audio.unit_size = 6.0
	add_child(_audio)

	protocol = Protocol.new()
	protocol.name = "Protocol"
	protocol.visible = false
	add_child(protocol)
	if not protocol_at.is_empty():
		protocol.place_over(protocol_at)
	protocol.again.used.connect(_read_again)
	protocol.put_down.connect(_on_put_down)
	_hang_signs.call_deferred()

func _hang_signs() -> void:
	if signs == null:  # the cellar; another place brings its own
		var baked := get_parent().get_node_or_null("HeatMeter")
		if baked != null and baked.has_method("hold"):
			signs = baked
		else:
			signs = HeatSigns.new()
			signs.name = "HeatSigns"
			signs.process_mode = Node.PROCESS_MODE_PAUSABLE
			add_child(signs)
	# you went out and came back, nobody has tidied up
	if _gs.state.has(LYING) and String(_gs.state[LYING].get("place", "")) == place_id:
		_lay(_gs.state[LYING]["report"], int(_gs.state[LYING]["day"]), false)

func _lay(what: Dictionary, day: int, thrown: bool) -> void:
	protocol.visible = true
	if protocol_at.is_empty():
		protocol.lay(what, day, door_pos, thrown)
	else:
		thrown = false
		protocol.lay(what, day, Vector3(protocol_at["at"][0], 0.0, protocol_at["at"][1]), false)
	protocol.again.enabled = not thrown

# Slept: the clock jumps by hours while you are in here. The paper goes into the stove.
func _tidy_after_sleep() -> void:
	var now := float(_gs.state["day"]) * 1440.0 + float(_gs.state["minutes"])
	if _clock_was >= 0.0 and now - _clock_was > float(GameData.load_data("heat_signs")["RAID_PROTOCOL"]["tidyMinutes"]) and _gs.state.has(LYING) and not protocol.reading:
		_gs.state.erase(LYING)
		protocol.visible = false
		protocol.again.enabled = false
	_clock_was = now

func _process(delta: float) -> void:
	_tidy_after_sleep()
	if running:
		tick(delta)
	elif HeatLogic.raid_due(_gs) and not get_tree().paused and not _hidden() and _gs.state.get("place", PlacesScript.home_id) == PlacesScript.home_id and (place_id if place_id != "" else "cellar") == PlacesScript.home_id:
		begin()  # the midnight check found home still hot

# The player cannot see the scene yet, and what covers it ends the pause when it goes (#1206): the loading screen or a fade
# (Places), or the pause menu, which lets the world go on while a room is open. The same for the black screen of a sleep (#1297).
func _hidden() -> bool:
	var places := get_node_or_null("/root/Places")
	var menu := get_node_or_null("/root/Menu")
	var bed := get_tree().get_first_node_in_group("bed")
	return (places != null and bool(places.get("fading"))) or (menu != null and str(menu.get("_mode")) != "") or (bed != null and bed.covers())

# "Przywiozłeś: ..." (Places.show_note) fades on the game's time, which stands still now: it waits for the end of the raid.
func _hold_note(on: bool) -> void:
	var places := get_node_or_null("/root/Places")
	var words: CanvasLayer = places.get("_words") if places != null else null
	if words != null:
		words.visible = not on

# Starts the scene: freeze the game, turn to the door, black bars on.
func begin() -> void:
	if running:
		return
	running = true
	phase = 0
	_t = 0.0
	_knocked = 0
	_shouted = false
	_murmured = false
	_step_clock = 0.0
	_leaving = -1.0
	get_tree().paused = true
	_hold_note(true)
	var hud := _hud()
	if hud != null:
		_was_hud_visible = hud.visible
		hud.visible = false
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		if watch_radius > 0.0 and player.global_position.distance_to(watch_spot) > watch_radius:
			player.global_position = watch_spot
		player.rotation.y = face  # you turn to the door (+x in the cellar)
		var head := player.get_node_or_null("Head") as Node3D
		if head != null:
			head.rotation.x = 0.0
	_build_stage()
	_build_bars()

func _build_stage() -> void:
	_stage = Node3D.new()
	add_child(_stage)
	_planks = Node3D.new()
	_planks.visible = false
	_stage.add_child(_planks)
	var rng := RandomNumberGenerator.new()
	rng.seed = 435
	var wood := _mat(Palette.WOOD)
	for i in (5 if splinters else 0):  # splinters left by the door
		var p := _box(_planks, Vector3(0.1, 0.03, 0.5 + rng.randf() * 0.4), Vector3(door_pos.x - 0.7 - rng.randf() * 0.7, 0.02, door_pos.z + (rng.randf() - 0.5) * 1.2), wood)
		p.rotation.y = rng.randf() * 3.0
	_flash = OmniLight3D.new()  # light flooding in from the corridor when the door goes
	_flash.light_color = Palette.FLASHLIGHT
	_flash.omni_range = 8.0
	_flash.light_energy = 0.0
	_flash.position = door_pos + Vector3(0.8, 0.4, 0)
	_stage.add_child(_flash)
	_officers.clear()
	for i in int(_s["officers"]):
		var o := build_officer()
		o.visible = false
		_stage.add_child(o)
		_officers.append(o)

# One officer: dark trousers, grey-green coat, flat cap, faceless grey head, a flashlight in the raised hand (policeRaid.js createOfficer).
# Plain work-coat and flat cap on purpose: no parade uniform (moodboard "What we avoid").
static func build_officer() -> Node3D:
	var g := Node3D.new()
	var dark := _mat(Palette.STEEL_DARK)
	var coat := _mat(Palette.GUARD_GREEN)
	var skin := _mat(Palette.CONCRETE)
	_box(g, Vector3(0.2, 0.85, 0.22), Vector3(-0.12, 0.43, 0), dark)
	_box(g, Vector3(0.2, 0.85, 0.22), Vector3(0.12, 0.43, 0), dark)
	_box(g, Vector3(0.52, 0.62, 0.3), Vector3(0, 1.15, 0), coat)
	_box(g, Vector3(0.14, 0.58, 0.16), Vector3(-0.34, 1.12, 0), coat)
	_box(g, Vector3(0.14, 0.14, 0.5), Vector3(0.34, 1.2, 0.2), coat)
	_box(g, Vector3(0.2, 0.2, 0.2), Vector3(0, 1.58, 0), skin)
	_box(g, Vector3(0.3, 0.1, 0.3), Vector3(0, 1.72, 0), dark)
	_box(g, Vector3(0.2, 0.03, 0.12), Vector3(0, 1.68, 0.14), dark)  # cap peak
	var pivot := Node3D.new()  # the beam points along the officer's +z
	pivot.name = "Beam"
	pivot.position = Vector3(0.34, 1.25, 0.4)
	g.add_child(pivot)
	var lamp := SpotLight3D.new()
	lamp.light_color = Palette.FLASHLIGHT
	lamp.light_energy = 2.0
	lamp.spot_range = 9.0
	lamp.spot_angle = 22.0
	lamp.rotation.y = PI  # Godot spots shine along -z
	pivot.add_child(lamp)
	return g

static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m

static func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

func _build_bars() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_root)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 0.91
		bar.anchor_bottom = 0.09 if top else 1.0
		_root.add_child(bar)
	_caption = Caption.new()
	add_child(_caption)
	_caption.setup({"pixelEvery": 500, "bottom": 0.11})  # above the lower bar
	_caption.layer = _layer.layer + 1

# One step of the scene (dt in seconds). Public so the test can run it without waiting.
func tick(dt: float) -> void:
	if not running:
		return
	if phase == 2:
		_walk_out(dt)
		return
	_t += dt
	var burst := float(_s["burst"])
	var walk_end := float(_s["walkEnd"])
	if phase == 0:
		var knocks: Array = _s["knocks"]
		if _knocked < knocks.size() and _t >= float(knocks[_knocked]):
			_play("knock", 1.0, 0.95 + _knocked * 0.03)
			_knocked += 1
		if not _shouted and _t >= float(_s["shout"]):
			_shouted = true
			_caption.write("", "", "„Milicja! Otwierać!”")
			_play("murmur", 0.5, 1.0)
		if _t >= burst:
			phase = 1
			_planks.visible = true
			_flash.light_energy = 3.0
			_play("bang", 1.0, 1.0)
			_caption.write("", "", "")
			for o in _officers:
				(o as Node3D).visible = true
				(o as Node3D).position = Vector3(door_pos.x + start_in, 0, door_pos.z)
		return
	var u := minf(1.0, (_t - burst) / (walk_end - burst))
	var ease_u := 1.0 - (1.0 - u) * (1.0 - u)
	_flash.light_energy = 3.0 * maxf(0.0, 1.0 - u * 1.4)
	for i in _officers.size():
		var o := _officers[i] as Node3D
		var stop: Vector2 = _stops[i % _stops.size()]
		var sx := door_pos.x + start_in
		o.position = Vector3(sx + (door_pos.x + stop.x - sx) * ease_u, absf(sin(_t * 6.0 + i)) * 0.03 if u < 1.0 else 0.0, door_pos.z + stop.y * ease_u)
		# face the room (-x), then sweep left and right
		o.rotation.y = -PI / 2.0 + sin(_t * 1.1 + i * 2.0) * 0.7 * (0.4 + u * 0.6)
		(o.get_node("Beam") as Node3D).rotation.x = 0.15 + sin(_t * 1.7 + i) * 0.12
	_step_clock -= dt
	if u < 1.0 and _step_clock <= 0.0:
		_step_clock = 0.4
		_play("steps", 0.8, 0.9 + randf() * 0.2)
	if not _murmured and u > 0.4:
		_murmured = true
		_play("murmur", 0.6, 1.0)
		_caption.write("", "", "„Rewizja. Nie ruszać się.”")
	if _t >= float(_s["confiscate"]):
		_throw_protocol()

func _throw_protocol() -> void:
	phase = 2
	_leaving = 0.0
	report = HeatLogic.carry_out_raid(_gs)  # takes the stuff, Heat drops, saved
	_caption.write("", "", "")
	_gs.state[LYING] = {"report": report, "day": int(_gs.state["day"])}
	if place_id != "":
		_gs.state[LYING]["place"] = place_id
	if signs != null:
		signs.refresh(false)  # nobody at the windows any more
	_lay(report, int(_gs.state["day"]), true)

# They go out the way they came, over the paper; then you bend down to it.
func _walk_out(dt: float) -> void:
	if _leaving < 0.0:
		return
	var whole := float(GameData.load_data("heat_signs")["RAID_PROTOCOL"]["leave"])
	_leaving += dt
	_t += dt
	var u := clampf(_leaving / whole, 0.0, 1.0)
	for i in _officers.size():
		var o := _officers[i] as Node3D
		var stop: Vector2 = _stops[i % _stops.size()]
		var out := clampf(u * 1.35 - [0.35, 0.0, 0.18][i % 3], 0.0, 1.0)  # the one who threw it goes last
		o.position = Vector3(door_pos.x + lerpf(stop.x, out_to, out), absf(sin(_t * 6.0 + i)) * 0.03 if out > 0.0 and out < 1.0 else 0.0, door_pos.z + stop.y * (1.0 - smoothstep(0.0, 0.75, out)))
		o.rotation.y = lerp_angle(o.rotation.y, PI / 2.0 if out > 0.0 else -PI / 2.0, minf(1.0, dt * 9.0))
		o.visible = out < 1.0
	_step_clock -= dt
	if _step_clock <= 0.0:
		_step_clock = 0.4
		_play("steps", 0.6, 0.9 + randf() * 0.2)
	if _leaving >= whole:
		_start_reading()

func _start_reading() -> void:
	_leaving = -1.0
	for o in _officers:
		(o as Node3D).visible = false
	_root.visible = false
	if not protocol_at.is_empty():  # it lies somewhere else: the scene is over
		close()
		signs.say(left_say)
		return
	protocol.read(get_tree().get_first_node_in_group("player") as Node3D)

# From the floor, later: the game waits while you read.
func _read_again() -> void:
	if running or protocol.reading or get_tree().paused:
		return
	get_tree().paused = true
	protocol.read(get_tree().get_first_node_in_group("player") as Node3D)

func _on_put_down() -> void:
	if running:
		close()
	else:
		get_tree().paused = false

func _input(event: InputEvent) -> void:
	if not running and not protocol.reading:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var k := (event as InputEventKey).physical_keycode
		if protocol.reading:
			if k == KEY_ESCAPE:
				protocol.leave()
			elif k == KEY_E or k == KEY_ENTER or k == KEY_SPACE:
				protocol.turn_page()
			get_viewport().set_input_as_handled()
		elif phase == 2 and (k == KEY_ESCAPE or k == KEY_E or k == KEY_ENTER or k == KEY_SPACE):
			_start_reading()  # no need to watch them walk out
		if k == KEY_ESCAPE:
			get_viewport().set_input_as_handled()  # Esc must not open the pause menu mid-raid

func close() -> void:
	if not running:
		return
	running = false
	phase = 0
	if protocol.reading:
		protocol.leave(true)
	protocol.again.enabled = true
	if _root != null:
		_root.queue_free()
		_root = null
	if _caption != null:
		_caption.queue_free()
		_caption = null
	if _stage != null:
		_stage.queue_free()
		_stage = null
	_officers.clear()
	var hud := _hud()
	if hud != null:
		hud.visible = _was_hud_visible
	_hold_note(false)
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	if running:
		close()
	elif protocol.reading:
		protocol.leave(true)

func _hud() -> CanvasLayer:
	var scene := get_tree().current_scene
	return scene.find_child("InteractHud", true, false) as CanvasLayer if scene != null else null

# ---- sounds, synthesised on first use (policeRaid.js sound()) ----

func _play(name: String, volume: float, rate: float) -> void:
	if DisplayServer.get_name() == "headless":
		return  # nothing to hear in tests
	name = String(sound_as.get(name, name))
	if not _sounds.has(name):
		_sounds[name] = _make_sound(name)
	_audio.stream = _sounds[name]
	_audio.volume_db = linear_to_db(volume)
	_audio.pitch_scale = rate
	Acoustics.muffle(_audio)
	_audio.play()

static func _make_sound(name: String) -> AudioStreamWAV:
	var rate := 22050
	var secs := {"knock": 0.22, "bang": 0.9, "murmur": 2.5, "steps": 0.2, "cardoor": 0.35, "chain": 1.1, "mud": 0.24}[name] as float
	var n := int(secs * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 435
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / float(rate)
		var noise := rng.randf() * 2.0 - 1.0
		var v := 0.0
		match name:
			"knock":  # dull knuckle thump on wood
				lp += 0.12 * (noise - lp)
				v = (sin(TAU * 95.0 * t) * 0.8 + lp * 0.7) * _env(t, 0.003, 0.04)
			"bang":  # the door giving way: heavy thud plus splinters
				lp += 0.2 * (noise - lp)
				v = (sin(TAU * 55.0 * t) * _env(t, 0.004, 0.12) + lp * 0.8 * _env(t, 0.004, 0.2) + (noise - lp) * 0.5 * _env(t, 0.01, 0.07)) * 0.9
			"murmur":  # radio chatter nobody can understand
				lp += 0.1 * (noise - lp)
				var talk := maxf(0.0, sin(TAU * 3.1 * t) * sin(TAU * 1.3 * t + 1.0))
				ph += TAU * (140.0 + 60.0 * sin(TAU * 2.2 * t)) / float(rate)
				v = (lp * 0.6 + sin(ph) * 0.15) * talk * minf(1.0, t / 0.1) * minf(1.0, (secs - t) / 0.3)
			"steps":  # boots on concrete
				lp += 0.15 * (noise - lp)
				v = lp * _env(t, 0.003, 0.035) * 0.9
			"cardoor":  # a tin car door slammed out on the road
				lp += 0.25 * (noise - lp)
				v = (sin(TAU * 130.0 * t) * 0.6 + lp) * _env(t, 0.002, 0.05) + sin(TAU * 610.0 * t) * 0.15 * _env(t, 0.002, 0.08)
			"chain":  # the gate chain dragged through the bars, links clanking
				var link := fposmod(t * 13.0 + sin(t * 31.0) * 0.4, 1.0) / 13.0
				v = (sin(TAU * 1870.0 * t) * 0.4 + sin(TAU * 2930.0 * t) * 0.25 + (noise - lp) * 0.35) * _env(link, 0.001, 0.014) * (1.0 - t / secs)
				lp += 0.3 * (noise - lp)
			"mud":  # a boot sucked out of wet ground
				lp += 0.06 * (noise - lp)
				v = lp * (_env(t, 0.008, 0.04) * 1.6 + maxf(0.0, sin(PI * (t - 0.12) / 0.1)) * 0.9 * float(t > 0.12))
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

# Attack/decay envelope (audio.js env).
static func _env(t: float, attack: float, decay: float) -> float:
	return minf(1.0, t / attack) * exp(-t / decay)
