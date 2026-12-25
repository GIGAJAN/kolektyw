# Debug viewer for the railway worker (#1102): open scenes/npc/worker_viewer.tscn and press F6.
# Keys: 1 = five men in a line, 2 = one man in every pose, 3 = face close-up, 4 = walking, from the side, 5 = from behind,
# Space = five new men (and a new man for the poses).
# Dark ground and cold dim light like a raid, plus the player's torch shining from the camera.
extends Node3D

## Turn of each pose toward the camera, degrees: the angle it reads best from (pee: only ever from behind).
const POSES := {"idle": 0.0, "walk": 78.0, "inspect": 50.0, "pee": 180.0, "alarm": 25.0}
const LINE := 5

var seeds := [37, 18, 17, 31, 36]   # the men in the line; the first one also shows the poses
var men: Array[RailwayWorker] = []   # the line first, then one per pose
var camera: Camera3D
var _view := "lineup"

func _ready() -> void:
	_environment()
	_populate()
	view(_view)

func _populate() -> void:
	for m in men:
		m.queue_free()
	men.clear()
	for i in LINE:
		var w := _man(seeds[i], Vector3((i - (LINE - 1) / 2.0) * 1.05, 0.0, 0.0), 0.0)
		var look := w.look
		_label(w, "%s «%s»\n%d lat, %.2f m" % [w.person.first, w.person.nick, look.age, look.height])
	for i in POSES.size():
		var state: String = POSES.keys()[i]
		var w := _man(seeds[0], Vector3((i - (POSES.size() - 1) / 2.0) * 1.25, 0.0, 0.0), POSES[state])
		w.play(state)
		_label(w, state)

func _man(look_seed: int, pos: Vector3, turn: float) -> RailwayWorker:
	var w := RailwayWorker.create(look_seed)
	w.position = pos
	w.rotation.y = PI + deg_to_rad(turn)   # he faces -Z; the camera stands at +Z
	add_child(w)
	men.append(w)
	return w

func _label(w: RailwayWorker, text: String) -> void:
	var l := Label3D.new()
	l.text = text
	l.pixel_size = 0.0026
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Palette.TEXT_PAPER
	l.outline_modulate = Palette.PANEL_DARK
	l.name = "Label"
	l.position.y = 2.0
	w.add_child(l)

## Places the camera: "lineup", "poses", "face", "face:<number in the line>", "walk", "back".
func view(mode: String) -> void:
	_view = mode
	var face := int(mode.get_slice(":", 1)) if mode.begins_with("face:") else 0
	var alone := {"face": face, "walk": LINE + 1}
	var key := mode.get_slice(":", 0)
	for i in men.size():
		men[i].visible = i == alone[key] if alone.has(key) else (i >= LINE) == (mode == "poses")
		(men[i].get_node("Label") as Label3D).visible = key != "face"
	var eye := Vector3(0.0, 1.5, 4.0)
	var target := Vector3(0.0, 1.0, 0.0)
	match key:
		"face":
			target = men[face].position + Vector3(0.0, float(men[face].look.height) - 0.20, 0.0)
			eye = target + Vector3(0.28, 0.02, 0.85)
		"walk":
			target = men[LINE + 1].position + Vector3(0.0, 0.95, 0.0)
			eye = target + Vector3.BACK.rotated(Vector3.UP, deg_to_rad(POSES.walk - 90.0)) * 3.0
		"poses":
			eye.z = 4.8
		"back":
			eye.z = -eye.z
	camera.position = eye
	camera.look_at(target)

func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Palette.FOG_RAID
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Palette.DAYLIGHT_COLD
	env.ambient_light_energy = 0.35
	env.fog_enabled = true
	env.fog_light_color = Palette.FOG_RAID
	env.fog_density = 0.02
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Palette.DAYLIGHT_COLD
	sun.light_energy = 0.35
	sun.rotation_degrees = Vector3(-50.0, -20.0, 0.0)
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = 50.0
	add_child(camera)
	camera.make_current()
	var torch := SpotLight3D.new()
	torch.light_color = Palette.FLASHLIGHT
	torch.light_energy = 1.6
	torch.spot_range = 14.0
	torch.spot_angle = 42.0
	torch.spot_attenuation = 0.6
	torch.position = Vector3(0.35, -0.2, 0.0)   # in the right hand, so faces keep some shadow
	camera.add_child(torch)
	var ground := MeshInstance3D.new()
	var slab := BoxMesh.new()
	slab.size = Vector3(40.0, 0.2, 40.0)
	ground.mesh = slab
	ground.position.y = -0.1
	ground.material_override = Palette.material("concrete_dark")
	add_child(ground)

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed:
		return
	match k.keycode:
		KEY_1: view("lineup")
		KEY_2: view("poses")
		KEY_3: view("face")
		KEY_4: view("walk")
		KEY_5: view("back")
		KEY_SPACE:
			for i in LINE:
				seeds[i] = randi() % 100000
			_populate()
			view(_view)
