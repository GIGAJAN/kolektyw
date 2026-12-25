# Debug viewer for the railway guard (#534): open scenes/npc/guard_viewer.tscn and press F6.
# Front row: one kaban per pose, with its name above (musor for the smoke). Back row: the four variants walking.
# Keys: 1 = overview, 2 = close-up of kaban's face and torch, 3 = variants, 4 = one guard from the side, 5 = the smoke.
# Dark ground, dim cold light and fog like the game, so the torch beams read the way they will in a raid.
extends Node3D

const GUARD := preload("res://scenes/npc/railway_guard.tscn")
const STATES := ["idle", "walk", "run", "look_around", "crouch_look", "shine_torch", "cuff", "smoke"]
const VARIANTS := ["kaban", "suchar", "kapiszon", "musor"]

## "all" = both rows; "single" = just one walking kaban (for measuring triangles and draw calls).
var layout := "all"
var guards := {}   # "<state>" or "walk_<variant>" -> RailwayGuard
var camera: Camera3D

func _ready() -> void:
	_environment()
	camera = Camera3D.new()
	camera.fov = 50.0
	add_child(camera)
	camera.make_current()
	if layout == "single":
		_add_guard("kaban", "walk", Vector3(0.0, 0.0, 0.0), "")
		view("single")
		return
	for i in STATES.size():
		_add_guard("musor" if STATES[i] == "smoke" else "kaban", STATES[i], Vector3((i - (STATES.size() - 1) / 2.0) * 1.4, 0.0, 1.0), STATES[i])
	for i in VARIANTS.size():
		_add_guard(VARIANTS[i], "walk", Vector3((i - 1.5) * 2.4, 0.0, -3.2), VARIANTS[i], "walk_" + VARIANTS[i])
	view("poses")

func _add_guard(variant: String, state: String, pos: Vector3, label: String, key := "") -> void:
	var g := GUARD.instantiate() as RailwayGuard
	g.variant = variant
	g.position = pos
	g.rotation.y = PI   # the guard faces -Z; turn him to the camera, which looks along -Z from +Z
	add_child(g)
	g.play(state)
	guards[key if key != "" else state] = g
	if label != "":
		var l := Label3D.new()
		l.text = label
		l.pixel_size = 0.0045
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.modulate = Palette.TEXT_PAPER
		l.outline_modulate = Palette.PANEL_DARK
		l.position = Vector3(0.0, 2.25, 0.0)
		g.add_child(l)   # a child of the guard, so hiding him hides his name

func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Palette.FOG_RAID
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Palette.DAYLIGHT_COLD
	env.ambient_light_energy = 0.3
	env.fog_enabled = true
	env.fog_light_color = Palette.FOG_RAID
	env.fog_density = 0.02
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Palette.DAYLIGHT_COLD
	sun.light_energy = 0.25
	sun.rotation_degrees = Vector3(-50.0, -20.0, 0.0)
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(40.0, 0.2, 40.0)
	ground.mesh = plane
	ground.position.y = -0.1
	ground.material_override = Palette.material("concrete_dark")
	add_child(ground)

## Places the camera: "poses" (default), "closeup", "variants", "side" or "side:<state>", "single",
## "cuff" (the cuffing guard as the caught player sees him), "smoke" (musor on a smoke break), "smoke_face", "dog" (four dogs: idle, sniff, lie, run).
func view(mode: String) -> void:
	if mode == "dog":
		_dog_view()
		return
	# The variants row is behind the pose row: hide the front row for its own picture.
	for key in guards:
		var shown := true
		if mode == "variants":
			shown = key.begins_with("walk_")
		elif mode.begins_with("side:") or mode in ["closeup", "cuff", "smoke", "smoke_face"]:
			var only := {"closeup": "shine_torch", "cuff": "cuff", "smoke": "smoke", "smoke_face": "smoke"}
			shown = key == only.get(mode, mode.substr(5))   # alone, so nobody stands in the way
		(guards[key] as Node3D).visible = shown
	if mode.begins_with("side:"):
		var side_guard := guards[mode.substr(5)] as Node3D
		camera.position = side_guard.position + Vector3(-3.4, 1.15, 0.0)
		camera.look_at(side_guard.position + Vector3(0.0, 0.95, 0.0))
		return
	match mode:
		"closeup":
			var g := guards.get("shine_torch") as Node3D
			camera.position = g.position + Vector3(0.5, 1.68, 1.55)
			camera.look_at(g.position + Vector3(-0.1, 1.5, 0.0))
		"cuff":
			var g := guards.get("cuff") as Node3D
			camera.position = g.position + Vector3(0.0, 1.6, 1.15)
			camera.look_at(g.position + Vector3(0.0, 1.25, 0.0))
		"smoke":
			var g := guards.get("smoke") as Node3D
			camera.position = g.position + Vector3(0.5, 1.35, 2.7)
			camera.look_at(g.position + Vector3(0.0, 1.0, 0.0))
		"smoke_face":
			var g := guards.get("smoke") as Node3D
			camera.position = g.position + Vector3(0.45, 1.62, 0.85)
			camera.look_at(g.position + Vector3(0.04, 1.62, 0.1))
		"variants":
			camera.position = Vector3(0.0, 1.9, 2.4)
			camera.look_at(Vector3(0.0, 1.0, -3.2))
		"side":
			var g := guards.values()[0] as Node3D
			camera.position = g.position + Vector3(3.2, 1.2, 0.0)
			camera.look_at(g.position + Vector3(0.0, 1.0, 0.0))
		"single":
			camera.position = Vector3(2.4, 1.3, 3.4)
			camera.look_at(Vector3(0.0, 1.0, 0.0))
		_:
			camera.position = Vector3(0.0, 2.3, 8.6)
			camera.look_at(Vector3(0.0, 1.0, -0.8))

# The guard's dog (dog_model.gd), made only when asked for, so the other pictures stay as they were.
func _dog_view() -> void:
	for key in guards:
		(guards[key] as Node3D).visible = false
	var modes := ["idle", "sniff", "lie", "run"]
	for i in modes.size():
		var d := DogModel.new()
		d.position = Vector3((i - 1.5) * 1.1, 0.0, 2.0)
		d.rotation.y = PI * 0.75   # three quarters: head, flank and legs all show
		add_child(d)
		d.play(modes[i])
	camera.position = Vector3(0.0, 1.2, 5.4)
	camera.look_at(Vector3(0.0, 0.35, 2.0))

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed:
		return
	match k.keycode:
		KEY_1: view("poses")
		KEY_2: view("closeup")
		KEY_3: view("variants")
		KEY_4: view("side")
		KEY_5: view("smoke")
