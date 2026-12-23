# The finale of the game (#867), started by the lever at the elevator's foot on the allotments: the capsule climbs the tether, you
# look up after it, then down from it as the garden goes into the fog, then up into the stars with the credits, and you wake under
# the lean-to at the next dawn and play on. A fixed camera, nothing for you to do; Esc held skips it.
# Alone the whole game stands still under it; in a room (#868) EVERYBODY plays it on his own machine (#1037): on the
# allotments only his own player is taken out; anywhere else it plays in a copy of them (elevator_ending_away.gd). A joint
# raid stands still meanwhile. The launch and the night that passes are the host's business (net_state.gd).
# Numbers and the order of the phases: data/ending.json. Added to the place by plots_elevator.gd, frees itself.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const Credits := preload("res://scripts/elevator_ending_credits.gd")
const Snd := preload("res://scripts/elevator_ending_sound.gd")
const Clank := preload("res://scripts/elevator_sound.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Acoustics := preload("res://scripts/acoustics.gd")
const Shelter := preload("res://scripts/plots/plots_shelter.gd")
const Aftermath := preload("res://scripts/elevator_aftermath.gd")

signal phase_changed(id: String)
signal finished

var phase := ""
var camera: Camera3D
var capsule: Node3D          # the flying copy of the stage-6 capsule, in the elevator's frame
var words: Credits
var risen := 0.0             # metres the capsule has climbed
var shared := false          # a room's film: flag and clock are the host's business
var room: Node               # the NetState of that room
var away := false            # in the copy: no player of his to move, nothing to save

var _cfg: Dictionary
var _el: Node3D              # ElevatorSite (plots_elevator.gd)
var _site: Node3D
var _player: Node3D          # CharacterBody3D, or a bare head in the copy of the allotments
var _env: Environment
var _sky: ShaderMaterial
var _marks := {}             # phase -> [start, end]
var _t := 0.0
var _esc := false
var _held := 0.0
var _arrived := false
var _paused := false
var _was_paused := false
var _screen: Node            # where the words go when the film itself is in a viewport of its own
var _waited := 0.0           # seconds in the dark, waiting for the others
var _reported := false
var _was := {}
var _hidden: Array[Node] = []
var _lights: Array[Light3D] = []  # their distance fade is off while the camera is far
var _lamp_red: StandardMaterial3D
var _red: OmniLight3D
var _glare: MeshInstance3D
var _rope: MeshInstance3D
var _lights_below: Array[MeshInstance3D] = []  # the few lamps of the garden, still seen through the haze
var _players := {}
var _bottom := 0.0           # the capsule's lowest point before it moves
var _work_energy := 0.0

static func start(elevator: Node3D, net_state: Node = null, screen: Node = null) -> Node3D:
	var e: Node3D = new()
	e.room = net_state
	e.shared = net_state != null
	e._screen = screen
	e.away = screen != null
	e.name = "Ending"
	e._el = elevator
	elevator.get_parent().add_child(e)
	return e

func length() -> float:
	return (_marks["fadein"] as Array)[1]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # moved per drawn frame (#701)
	_cfg = GameData.load_data("ending")
	var t := 0.0
	for p: Array in _cfg["phases"]:
		_marks[String(p[0])] = [t, t + float(p[1])]
		t += float(p[1])
	_site = get_parent()
	if shared:
		room.film = self
	_player = _site.get_node("Player")
	_env = (_site.get_node("WorldEnvironment") as WorldEnvironment).environment
	_sky = _env.sky.sky_material as ShaderMaterial
	_site.get_node("Daylight").call("force", float(_cfg["nightHour"]))  # first: it shows and hides things itself
	_freeze()
	_build_capsule()
	_build_camera()
	_light_points()
	words = Credits.new()
	(_screen if away else self).add_child(words)
	words.plan(GameData.load_data("credits")["CREDITS"], _cfg["credits"], float(_cfg["phases"][4][1]))
	var lamp: Light3D = _el.get("light")
	_work_energy = lamp.light_energy
	_sounds()
	_enter("pull")

func _freeze() -> void:
	var net := get_node_or_null("/root/Net")
	_paused = net == null or not net.get("online") or (shared and room.in_raid())
	_was_paused = get_tree().paused
	if _paused:
		get_tree().paused = true
	_was = {"mode": _player.process_mode, "sky_affect": _env.fog_sky_affect, "horizon": _sky.get_shader_parameter("horizon"), "eyes": _player.get_node("Head/Camera3D")}
	_player.process_mode = Node.PROCESS_MODE_DISABLED  # as when knocked out: no walking, looking or using
	_player.set("velocity", Vector3.ZERO)
	if _player.has_method("show_arms"):
		_player.call("show_arms", false)
	var torch := _player.get_node_or_null("Head/Camera3D/Flashlight") as Light3D
	if torch != null:
		_hide(torch)
	# no prompts, bags or debug words over the film; the retro pass stays
	for c: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if c.name != &"RetroPass" and (c as CanvasLayer).visible and not is_ancestor_of(c) and not c.is_ancestor_of(self):
			_hide(c)
	for title: String in ["FarGlow", "HeatSigns"]:  # they ignore the fog and would hang in the dark from above
		var n := _site.get_node_or_null(title)
		if n != null:
			_hide(n)
	for l: Light3D in _site.find_children("*", "Light3D", true, false):
		if l.distance_fade_enabled:
			l.distance_fade_enabled = false
			_lights.append(l)

func _hide(n: Node) -> void:
	if n.get("visible") == true:
		n.set("visible", false)
		_hidden.append(n)

func _restore() -> void:
	for n in _hidden:
		if is_instance_valid(n):
			n.set("visible", true)
	_hidden.clear()
	for l in _lights:
		if is_instance_valid(l):
			l.distance_fade_enabled = true
	_lights.clear()
	if is_instance_valid(_player):
		_player.process_mode = _was["mode"]
		if _player.has_method("show_arms"):
			_player.call("show_arms", true)
		(_was["eyes"] as Camera3D).make_current()
	_env.fog_sky_affect = _was["sky_affect"]
	_sky.set_shader_parameter("horizon", _was["horizon"])
	if _paused:
		get_tree().paused = _was_paused
		_paused = false

# Left the place in the middle of it: nothing may stay frozen, and the room must not wait for me.
func _exit_tree() -> void:
	if not _arrived and _paused:
		get_tree().paused = _was_paused
	_report()

func _report() -> void:
	if shared and not _reported and is_instance_valid(room):
		_reported = true
		room.film_done()

# At the end of the black, in a room: the others may still be watching (one of them skipped, or I did). On a raid I wait for
# every one of them, since the raid stands still until then; elsewhere no longer than the data's seconds.
func _waits(delta: float) -> bool:
	_report()
	if not is_instance_valid(room) or not room.film_on:
		return false
	_waited += delta
	return room.in_raid() or _waited < float(_cfg["room"]["skipWaitS"])

# The capsule that flies is a copy of the parts that stood on the mast, with its own red lamp.
func _build_capsule() -> void:
	capsule = Node3D.new()
	capsule.name = "Capsule"
	_el.add_child(capsule)
	var look := _el.get_node("Look")
	for title: String in ["Stage6_Launch", "Stage6_LampLit"]:
		var from := look.get_node(title) as MeshInstance3D
		var mi := from.duplicate() as MeshInstance3D
		capsule.add_child(mi)
		mi.transform = from.transform
		mi.visible = true  # the original is hidden by now
		if title == "Stage6_LampLit":
			_lamp_red = (from.mesh.surface_get_material(0) as StandardMaterial3D).duplicate()
			_lamp_red.emission_enabled = true
			mi.material_override = _lamp_red
			_red = OmniLight3D.new()
			_red.light_color = Pal.WARNING_RED
			_red.omni_range = 3.5
			_red.light_specular = 0.0
			_red.position = (mi.transform * mi.get_aabb()).get_center() + Vector3(0, 0.3, 0)
			capsule.add_child(_red)
		else:
			_bottom = (mi.transform * mi.get_aabb()).position.y
		_hide(from)
	var work: Dictionary = _cfg["capsule_light"]  # a bulb on a lead under it, or nobody sees it go
	var bulb := OmniLight3D.new()
	bulb.light_color = Pal.TORCH_BULB
	bulb.light_energy = float(work["energy"])
	bulb.omni_range = float(work["range"])
	bulb.light_specular = 0.0
	bulb.position = _v(work["at"]) + Vector3(0, _bottom, 0)
	capsule.add_child(bulb)
	_rope = _make_rope()
	_el.add_child(_rope)

# The tether fades out into the fog above the mast; from high up it has to be there, all the way to the capsule.
func _make_rope() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := float(GameData.load_data("plots/elevator")["tether"]["r"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 867
	const PARTS := 60
	for k in PARTS:  # one unit high in lengths of its own shade, stretched to the capsule
		var tone := Pal.COPPER.lerp(Pal.RUST, rng.randf() * 0.7)
		for side in 5:
			var a := Vector3(cos(TAU * side / 5.0) * r, 0, sin(TAU * side / 5.0) * r)
			var b := Vector3(cos(TAU * (side + 1) / 5.0) * r, 0, sin(TAU * (side + 1) / 5.0) * r)
			var lo := Vector3(0, float(k) / PARTS, 0)
			var hi := Vector3(0, float(k + 1) / PARTS, 0)
			for v: Vector3 in [a + lo, b + lo, b + hi, a + lo, b + hi, a + hi]:
				st.set_color(tone)
				st.add_vertex(v)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = Pal.CONCRETE_DARK  # dimmed: it is night
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Rope"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.position.y = float(GameData.load_data("plots/elevator")["mast"]["high"])
	mi.scale.y = 0.01
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _build_camera() -> void:
	var eyes: Camera3D = _was["eyes"]
	camera = Camera3D.new()
	camera.name = "EndingCamera"
	camera.near = 0.05
	camera.far = 700.0
	camera.cull_mask = eyes.cull_mask
	add_child(camera)
	camera.global_transform = eyes.global_transform
	camera.fov = eyes.fov
	camera.make_current()
	_glare = MeshInstance3D.new()
	var g: Dictionary = _cfg["lamp_glare"]
	var q := QuadMesh.new()
	q.size = Vector2.ONE * float(g["size"])
	_glare.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(_star(Pal.BRICK_LIGHT, Pal.WARNING_RED))
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.disable_fog = true
	_glare.material_override = m
	_glare.position = _v(g["at"])
	_glare.visible = false
	camera.add_child(_glare)

# One hard warm point where each lamp of the garden burns.
func _light_points() -> void:
	var b: Dictionary = _cfg["lights_below"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(_star(Pal.TORCH_BULB, Pal.SODIUM_LAMP))
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.disable_fog = true
	m.no_depth_test = true  # the lamps hang under roofs and shades
	for path: String in b["at"]:
		var from := _site.get_node_or_null(path) as Node3D
		if from == null:
			continue
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2.ONE * float(b["size"])
		mi.mesh = q
		mi.material_override = m
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_position = from.global_position
		_lights_below.append(mi)

# A small hard glow broken up in an ordered dither: no bloom (as the torches of plots_heat.gd).
static func _star(core: Color, rim: Color) -> Image:
	var bayer := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var d := Vector2(x - 7.5, y - 7.5).length() / 8.0
			if 1.15 - d * 1.5 > (bayer[(y % 4) * 4 + x % 4] + 0.5) / 16.0:
				img.set_pixel(x, y, core if d < 0.22 else rim)
	return img

func _sounds() -> void:
	for kind: String in ["winch", "hum"]:
		var p := AudioStreamPlayer.new()
		p.name = kind
		p.stream = Snd.stream(kind)
		p.bus = Acoustics.world_bus()
		add_child(p)
		_players[kind] = p
	var clunk := AudioStreamPlayer.new()
	clunk.stream = Clank.stream("clank")
	clunk.bus = Acoustics.world_bus()
	clunk.pitch_scale = 0.6  # deeper than a part set down: a big switch closing
	clunk.volume_db = linear_to_db(float(_cfg["sounds"]["clunk"]))
	add_child(clunk)
	_players["clunk"] = clunk
	if Sfx.available():
		clunk.play()

# 0 = silent, 1 = the data's loudness; pitch from the first to the second number as `up` goes 0..1.
func _voice(kind: String, gain: float, up: float) -> void:
	var p: AudioStreamPlayer = _players[kind]
	if gain <= 0.001 or not Sfx.available():
		p.stop()
		return
	var range_: Array = _cfg["sounds"]["pitch"]
	p.volume_db = linear_to_db(gain * float(_cfg["sounds"][kind]))
	p.pitch_scale = lerpf(float(range_[0]), float(range_[1]), up)
	if not p.playing:
		p.play()

# Keys are the film's alone: no pause card, no debug keys. Esc is only remembered as held.
func _input(event: InputEvent) -> void:
	if take_key(event):
		get_viewport().set_input_as_handled()

# True = the key was the film's. In the copy of the allotments the keys come from elevator_ending_away.gd.
func take_key(event: InputEvent) -> bool:
	if not event is InputEventKey or _arrived:
		return false
	var k := event as InputEventKey
	if k.physical_keycode == KEY_ESCAPE:
		_esc = k.pressed
	return true

func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	_t += delta
	var skip: Dictionary = _cfg["skip"]
	var cut := float((_marks["fadeout"] as Array)[0])
	_held = _held + delta if _esc and _t >= float(skip["after"]) and _t < cut else 0.0
	if _held >= float(skip["hold"]):
		_t = cut
		_held = 0.0
		words.clear()
	var wait_at := float((_marks["fadein"] as Array)[0])
	var holding := shared and not _arrived and _t >= wait_at and _waits(delta)
	if holding:
		_t = wait_at - 0.001  # the last instant of the black
	var id := ""
	for p: Array in _cfg["phases"]:
		if _t >= float((_marks[p[0]] as Array)[0]):
			id = String(p[0])
	while phase != id:  # every phase is entered, also after a skip
		_enter(String(_cfg["phases"][_index(phase) + 1][0]))
	if _t >= length():
		finished.emit()
		queue_free()
		return
	words.hint(String(skip["hint"]) if _t >= float(skip["after"]) and _t < float(skip["after"]) + float(skip["hintS"]) and _t < cut else "")
	if holding and _waited > 0.5:  # not for the flicker of a slow line
		words.hint(String(_cfg["room"]["waiting"]))
	_frame()

func _index(id: String) -> int:
	for i in (_cfg["phases"] as Array).size():
		if _cfg["phases"][i][0] == id:
			return i
	return -1

func _enter(id: String) -> void:
	phase = id
	if id == "fadein":
		_arrive()
	phase_changed.emit(id)

# 0..1 through a phase.
func _k(id: String) -> float:
	var m: Array = _marks[id]
	return clampf((_t - float(m[0])) / (float(m[1]) - float(m[0])), 0.0, 1.0)

func _frame() -> void:
	if phase == "fadein":
		words.black(1.0 - _k("fadein"))
		return
	_climb()
	var blink: Dictionary = _cfg["lamp_glare"]
	var on := fmod(_t, float(blink["blink"])) < float(blink["blink"]) * float(blink["lit"])
	_lamp_red.emission_energy_multiplier = 1.6 if on else 0.0
	_red.light_energy = 0.9 if on else 0.0
	if phase == "pull" or phase == "liftoff":  # the work lamp stutters as the winch takes the load
		var f: Dictionary = _cfg["flicker"]
		var lamp: Light3D = _el.get("light")
		var low := hash(int(_t / float(f["every"]))) % 7 < 2 and (phase == "pull" or _k("liftoff") < 0.4)
		lamp.light_energy = _work_energy * (float(f["low"]) if low else 1.0)
	match phase:
		"pull":
			_voice("winch", _k("pull"), 0.0)
			_voice("hum", _k("pull") * 0.5, 0.0)
			_look_at_the_lever()
		"liftoff":
			_voice("winch", 1.0, _k("liftoff") * 0.6)
			_voice("hum", 0.5 + 0.5 * _k("liftoff"), _k("liftoff") * 0.6)
			_from_the_ground()
		"lookdown":
			_voice("winch", 1.0 - _k("lookdown"), 0.6)
			_voice("hum", 1.0, 0.6 + 0.4 * _k("lookdown"))
			_look_down(0.0)
		"sky", "credits", "fadeout":
			_voice("winch", 0.0, 0.0)
			_voice("hum", 0.6 * (1.0 - _k("fadeout")), 1.0)
			var tilt := clampf((_t - float((_marks["sky"] as Array)[0])) / float(_cfg["sky_view"]["tiltS"]), 0.0, 1.0)
			_look_down(smoothstep(0.0, 1.0, tilt))
			_glare.visible = on and tilt > 0.5
			if phase == "credits":
				words.show_at(_t - float((_marks["credits"] as Array)[0]))
			if phase == "fadeout":
				words.black(_k("fadeout"))

# Where the capsule is: gathering speed from the mast, then evenly on and on.
func _climb() -> void:
	var c: Dictionary = _cfg["climb"]
	var a := float(c["liftoff"])
	var b := float(c["lookdown"])
	if phase == "pull":
		risen = 0.0
	elif phase == "liftoff":
		risen = a * pow(_k("liftoff"), 2.0)
	elif phase == "lookdown":  # starts at the speed lift-off ended with, ends at the cruising one
		var m: Array = _marks["lookdown"]
		var lm: Array = _marks["liftoff"]
		var span := float(m[1]) - float(m[0])
		var v0 := 2.0 * a / (float(lm[1]) - float(lm[0]))
		risen = cubic_hermite(a, v0 * span, b, float(c["cruise"]) * span, _k("lookdown"))
	else:
		risen = b + float(c["cruise"]) * (_t - float((_marks["lookdown"] as Array)[1]))
	capsule.position.y = risen
	var top := _bottom + risen
	_rope.scale.y = maxf(0.01, top - _rope.position.y)

static func cubic_hermite(p0: float, m0: float, p1: float, m1: float, k: float) -> float:
	var k2 := k * k
	var k3 := k2 * k
	return (2.0 * k3 - 3.0 * k2 + 1.0) * p0 + (k3 - 2.0 * k2 + k) * m0 + (-2.0 * k3 + 3.0 * k2) * p1 + (k3 - k2) * m1

# The lever goes down in front of your eyes, then you lift them to the mast.
func _look_at_the_lever() -> void:
	var eyes: Camera3D = _was["eyes"]
	camera.global_transform = eyes.global_transform
	var lever := _el.get_node_or_null("Lever") as Node3D
	if lever == null:
		return
	var to := Basis.looking_at(lever.global_position + Vector3(0, 1.1, 0) - camera.global_position)
	var mast := Basis.looking_at(_el.to_global(Vector3(0, _bottom, 0)) - camera.global_position)
	var down := smoothstep(0.0, 0.2, _k("pull"))
	var up := smoothstep(0.55, 1.0, _k("pull"))
	camera.global_basis = eyes.global_basis.slerp(to, down).slerp(mast, up)

func _from_the_ground() -> void:
	var g: Dictionary = _cfg["ground_view"]
	camera.fov = lerpf(float(g["fov"][0]), float(g["fov"][1]), smoothstep(0.0, 1.0, _k("liftoff")))
	camera.global_position = _el.to_global(_v(g["at"]))
	camera.look_at(_el.to_global(Vector3(0, _bottom + risen + float(g["aim_up"]), 0)))
	_env.fog_depth_begin = float(g["fog"][0])
	_env.fog_depth_end = float(g["fog"][1])

# tilt 0 = straight down from the capsule, 1 = up into the stars.
func _look_down(tilt: float) -> void:
	var d: Dictionary = _cfg["down_view"]
	var s: Dictionary = _cfg["sky_view"]
	camera.fov = float(d["fov"])
	camera.global_position = _el.to_global(_v(d["off"]) + Vector3(0, _bottom + risen, 0))
	var yaw := deg_to_rad(float(d["yaw"]) + float(d["turn"]) * _k("lookdown"))
	var pitch := deg_to_rad(lerpf(-89.9, float(s["pitch"]), tilt))
	camera.global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var fog := _row(d["fog"], camera.global_position.y)
	_env.fog_depth_begin = fog.x
	_env.fog_depth_end = fog.y
	_env.ambient_light_energy = float(d["ambient"])
	_sun_times(float(d["moon"]))
	_env.fog_sky_affect = 1.0 - tilt  # below, the haze takes the end of the world; above, the sky is clear
	_sky.set_shader_parameter("horizon", _env.fog_light_color)  # or the end of the ground shows as a ring while the head comes up
	for g in _lights_below:
		g.visible = tilt < 0.5
	var dl := _site.get_node("Daylight")
	var night: Dictionary = dl.get("now")
	_sky.set_shader_parameter("stars", lerpf(float(night["sky_stars"]), float(s["stars"]), tilt))
	_sky.set_shader_parameter("cloud", lerpf(float(night["sky_cloud"]), float(s["cloud"]), tilt))

func _sun_times(k: float) -> void:
	var dl := _site.get_node("Daylight")
	(_site.get_node("Moon") as DirectionalLight3D).light_energy = float((dl.get("now") as Dictionary)["sun_energy"]) * k

# Between the rows [height, begin, end].
static func _row(rows: Array, h: float) -> Vector2:
	var i := 0
	while i < rows.size() - 2 and h > float(rows[i + 1][0]):
		i += 1
	var a: Array = rows[i]
	var b: Array = rows[i + 1]
	var k := clampf((h - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
	return Vector2(lerpf(float(a[1]), float(b[1]), k), lerpf(float(a[2]), float(b[2]), k))

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

# Under the black: the capsule is gone for good, it is the next dawn, you stand in the lean-to.
func _arrive() -> void:
	_arrived = true
	for p: AudioStreamPlayer in _players.values():
		p.stop()
	words.clear()
	words.hint("")
	words.black(1.0)
	capsule.free()
	_rope.free()
	camera.free()
	_el.get("light").light_energy = _work_energy
	var gs := get_node("/root/GameState")
	if not shared:
		Aftermath.mark(gs)
		Aftermath.to_dawn(gs, get_node_or_null("/root/WorldClock"))
	var place: Transform3D = _site.global_transform * Shelter.place(GameData.load_data("plots/shelter"))
	var w: Dictionary = _cfg["wake"]
	_player.global_position = place * (_v(w["at"]) + Vector3(0, 0, _wake_step()))
	_player.global_rotation.y = place.basis.get_euler().y + deg_to_rad(float(w["yaw"]))
	(_player.get_node("Head") as Node3D).rotation.x = 0.0
	_player.reset_physics_interpolation()
	_restore()
	_site.get_node("Daylight").call("release")
	_el.call("refresh")
	if not away:
		gs.save_game()

# In a room two must not wake inside each other: the second one a step further out.
func _wake_step() -> float:
	var net := get_node_or_null("/root/Net")
	if not shared or net == null or not net.players.has(net.my_id()):
		return 0.0
	return float(net.players[net.my_id()]["colour_idx"]) * float(_cfg["wake_apart"])
