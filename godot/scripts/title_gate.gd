# The title screen where the game begins (#1049): data/menu.json "titleView": "gate" ("stairwell" is the older one). The gate of the allotments at night, seen from the road. The six things of the menu are those of the stairwell, unchanged and
# in the same places, so everything you walk up to (title_board.gd, title_key.gd, title_cabinet.gd, title_mailboxes.gd) works as before:
# here they hang on two posts by the road and on a watchman's booth of planks; the bike you came on is the way out ("quit").
# What stands behind them is the real place: its baked look, sky, moon and lamp, only shifted (cfg "world"). It takes seconds to
# read, so the things of the menu are there at once, under their own bulb, and the place comes out of the dark behind them.
# The stairwell's own frame: x right, -z ahead; the ground lies at cfg "world"[1], because the plank door stands that low.
extends "res://scripts/title_stairwell_set.gd"

const GameData := preload("res://scripts/game_data.gd")
const RaidVehicle := preload("res://scripts/raid_vehicle.gd")
const NIGHT := "res://places/plots/night.tres"
const SITE := "res://places/plots/site_look.scn"
const HUT := "res://places/plots/guardhouse_look.scn"
const SHED := "res://places/plots/shed_stove_look.scn"
const MAST := "res://places/plots/elevator_look.scn"
const FILES := [NIGHT, SITE, HUT, SHED, MAST]
const GateArt := preload("res://scripts/title_gate_art.gd")
const MIRROR := 25.6                    # where the finely painted ground ends; beyond it, under your feet, the same tiles once more, mirrored
const PLANKS := Rect2(0, 0.4, 1, 0.36)  # of the picture of the plank door: only boards, no hinges or hasp

const BEHIND := 1 << 10                 # the place's own render layer: only its moon and its lamp throw its shadows, the menu's three small lamps do not (they took 800 draw calls)

var _ground := 0.0
var _env: Environment
var _red: StandardMaterial3D
var _camera: Camera3D
var _world: Node3D
var _parts := {}                        # path -> what it holds, once it is read
var _reading := ""
var _todo: Array[Callable] = []         # what is still to be built, one a frame
var _asked := false
var _shown := -1.0                      # how far the place has come out of the dark, 0..1; below 0 = it is not built yet
var _bright := {}                       # its lights -> how strong they burn
var _was_t := 0.0

# Everything of the menu is painted as in the stairwell, but the notice board is the gardeners' (#1050).
func _mat(tex: String, lit := true) -> StandardMaterial3D:
	return super("gate_board" if tex == "board" else tex, lit)

func dress(camera: Camera3D, torch: Light3D) -> void:
	torch.shadow_caster_mask = 1
	_camera = camera
	camera.environment = _env
	camera.far = 220.0

# ---- the place behind (the stairwell had walls here) ----

func _shell() -> void:
	_ground = float(_cfg["world"][1])
	_env = Environment.new()  # until the place is there: the dark
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Palette.NEAR_BLACK
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Palette.DAYLIGHT_COLD
	var first := get_child_count()
	_booth()
	_posts()
	_one_mesh(first)
	_block()
	_read_next()

# In the background, one file after the other: whoever leaves the title then waits for one at most.
func _read_next() -> void:
	_reading = ""
	for path: String in FILES:
		if not _parts.has(path):
			if ResourceLoader.load_threaded_request(path) == OK:
				_reading = path
				return
			_parts[path] = load(path)

func _exit_tree() -> void:  # a file still being read when the game quits would end in errors
	if _reading != "":
		ResourceLoader.load_threaded_get(_reading)
		_reading = ""

func is_whole() -> bool:
	return _shown >= 1.0

# Called every frame: wait for the files, build one thing a frame, then let the light come up.
func _grow(delta: float) -> void:
	if _shown >= 0.0:
		if _shown < 1.0:
			_shown = minf(1.0, _shown + delta / float(_cfg["comesOut"]))
			_let_light_in()
		return
	if not _asked:
		if _reading != "":
			if ResourceLoader.load_threaded_get_status(_reading) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				_parts[_reading] = ResourceLoader.load_threaded_get(_reading)
				_read_next()
			return
		_asked = true
		_plan()
		return
	if not _todo.is_empty():
		(_todo.pop_front() as Callable).call()

func _plan() -> void:
	var site: Dictionary = GameData.load_data("plots/site")
	var w: Array = _cfg["world"]
	_world = Node3D.new()
	_world.name = "World"
	_world.position = Vector3(w[0], w[1], w[2])
	_world.visible = false
	add_child(_world)
	_todo = [_garden, _night.bind(_world, site), _road.bind(_world), _lamp.bind(_world, site),
		_look.bind(HUT, GameData.load_data("plots/guardhouse")), _look.bind(SHED, GameData.load_data("plots/sheds")["stove"]),
		_mast.bind(_world), _sign.bind(_world, site), _puddles, _wood.bind(site["edge"])]
	# The wood comes down to the fence on both sides of the road
	for line: Array in _cfg["wood"]:
		var near: Dictionary = (site["edge"] as Dictionary).duplicate()
		near.merge({"line": line, "far": {}, "rows": [near["rows"][0]]}, true)
		_todo.append(_wood.bind(near))
	_todo.append(_whole)

func _garden() -> void:
	var look := (_parts[SITE] as PackedScene).instantiate()
	look.name = "Look"
	_world.add_child(look)

func _look(path: String, c: Dictionary) -> void:
	var n: Node3D = (_parts[path] as PackedScene).instantiate()
	n.position = Vector3(c["at"][0], 0, c["at"][1])
	n.rotation_degrees.y = float(c["ry"])
	_world.add_child(n)

func _wood(edge: Dictionary) -> void:
	var night := edge.duplicate()
	night.erase("day")  # it is always night here
	DarkEdge.build(_world, night, _env)

func _whole() -> void:
	for g: GeometryInstance3D in _world.find_children("*", "GeometryInstance3D", true, false):
		g.layers = BEHIND
	for l: Light3D in _world.find_children("*", "Light3D", true, false):
		_bright[l] = l.light_energy
	_world.visible = true
	_parts = {}
	if _camera != null:
		_camera.environment = _env
	_shown = 0.0
	_let_light_in()

func _let_light_in() -> void:
	var k := smoothstep(0.0, 1.0, _shown)
	for l: Light3D in _bright:
		l.light_energy = float(_bright[l]) * k
	_env.background_energy_multiplier = k
	for n: Node in _world.find_children("Wood", "", true, false):  # it is not lit by lamps, so it steps out of the dark
		(n as Node3D).visible = _shown > 0.3

func _bulb_lamp() -> void:
	super()
	for l: Light3D in find_children("*", "Light3D", false, false) + _bulb_arm.find_children("*", "Light3D", false, false):
		l.shadow_caster_mask = 1

func _night(world: Node3D, site: Dictionary) -> void:  # as plots_site.gd _night and _moon at 23:00
	_env = (_parts[NIGHT] as Environment).duplicate(true)
	var we := WorldEnvironment.new()  # only for Depot6Moon, which looks for these two by name; the camera carries the air
	we.name = "WorldEnvironment"
	we.environment = _env
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	world.add_child(we)
	world.add_child(moon)
	Depot6Moon.apply(world)
	var n: Dictionary = site["night"]
	_env.ambient_light_color = _color(n["sky"]["color"])
	_env.fog_light_color = _color(n["fog"]["color"]) * float(n["fog"]["share"])
	_env.fog_depth_begin = float(n["fog"]["begin"])
	var yaw := deg_to_rad(float(site["moon"]["yaw"]))
	var up := deg_to_rad(float(site["moon"]["height"]))
	var to := Vector3(-sin(yaw) * cos(up), sin(up), -cos(yaw) * cos(up))
	moon.basis = Basis.looking_at(-to)
	moon.light_energy *= float(n["moon"])
	(_env.sky.sky_material as ShaderMaterial).set_shader_parameter("moon_dir", to)
	we.free()

static func _color(title: String) -> Color:
	return (Palette as GDScript).get_script_constant_map()[title]

func _road(world: Node3D) -> void:
	var flip := Node3D.new()
	flip.position = Vector3(0, 0.05, MIRROR * 2.0)  # over the coarse picture that lies here; the step is behind the beam
	flip.scale.z = -1.0
	world.add_child(flip)
	for title: String in ["Ground31", "Ground32", "Ground33", "Puddles"]:
		flip.add_child(world.get_node("Look/" + title).duplicate())

func _lamp(world: Node3D, site: Dictionary) -> void:
	var post := LampPost.build(world, site["lamp"])
	(post.get_node("Light") as Light3D).light_specular = 0.0
	post.get_node("PostBody").free()
	# What the wet road throws back up at the name over the gate: the lamp itself hangs behind it
	var s: Dictionary = _cfg["signLight"]
	var back := SpotLight3D.new()
	back.light_color = _color(site["lamp"]["color"])
	back.light_energy = float(s["energy"])
	back.light_specular = 0.0
	back.spot_range = float(s["range"])
	back.spot_angle = float(s["angle"])
	back.shadow_enabled = false
	back.position = Vector3(s["at"][0], s["at"][1], s["at"][2])
	back.basis = Basis.looking_at(Vector3(s["aim"][0], s["aim"][1], s["aim"][2]) - back.position)
	world.add_child(back)

func _mast(world: Node3D) -> void:
	var m: Dictionary = _cfg["mast"]
	var look: Node3D = (_parts[MAST] as PackedScene).instantiate()
	look.position = Vector3(m["at"][0], 0, m["at"][1])
	world.add_child(look)
	for title: String in ["LanternLit", "Stage3_LampLit", "Stage5_WindowLit"]:
		(look.get_node(title) as Node3D).visible = false
	var red := look.get_node("Stage6_LampLit") as MeshInstance3D
	_red = red.mesh.surface_get_material(0).duplicate()  # its own: the place's lamp keeps its time
	_red.disable_fog = true  # from out here the capsule is one black shape in the haze, the lamp on it must still be seen
	red.material_override = _red
	var big := float(m["big"])
	red.scale = Vector3.ONE * big
	red.position = red.get_aabb().get_center() * (1.0 - big)

# In the garden the name is painted on the side of the plate that looks at the garden; here the road can read it too.
func _sign(world: Node3D, site: Dictionary) -> void:
	var s: Dictionary = _cfg["sign"]
	var gate := Vector3(site["fence"]["gate"][0], 0, float(site["fence"]["half"][1]) + float(s["z"]))
	var a := gate + Vector3(s["x"][0], s["top"][1], 0)
	_quad("gate_sign", a, gate + Vector3(s["x"][1], s["top"][0], 0) - a, gate + Vector3(s["x"][0], s["bottom"][1], 0) - a, world)

# Three puddles more, with the lamp in them: each lies on the line from your eye to the lamp and is turned along it.
func _puddles() -> void:
	var sheet := GateArt.PUDDLES[-1] as Rect2
	var size := Vector2((GateArt.PUDDLES[0] as Rect2).size.x, sheet.end.y)
	var m := _mat("gate_puddles", false).duplicate() as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var list: Array = _cfg["puddles"]
	for i in list.size():
		var r: Rect2 = GateArt.PUDDLES[i]
		var at := Vector3(list[i]["at"][0], _ground + float(list[i]["y"]), list[i]["at"][1])
		var away := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(float(list[i]["yaw"])))
		var right := away.cross(Vector3.UP)
		var u := right * r.size.x * float(list[i]["size"])
		var v := -away * r.size.y * float(list[i]["size"])
		var p := _quad("gate_puddles", at - u * 0.5 - v * 0.5, u, v, null, Rect2(r.position / size, r.size / size), false)
		p.material_override = m
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.reparent(_world)

# ---- what the things of the menu hang on ----

func _booth() -> void:  # the wicket is its door; the fuse cabinet hangs in the recess beside it
	var top := 2.42
	var low := _ground - 0.1
	var h := top - low
	for f: Array in [[Vector3(1.3, top, -2.5), Vector3(1.05, 0, 0), h - 1.88], [Vector3(0.66, top, -3.02), Vector3(0.66, 0, 0), h], [Vector3(1.3, top, -3.02), Vector3(0, 0, 0.52), h],
			[Vector3(0.66, top, -4.4), Vector3(0, 0, 1.38), h], [Vector3(2.35, top, -2.5), Vector3(0, 0, -1.9), h]]:
		_quad("cellar", f[0], f[1], Vector3(0, -f[2], 0), null, Rect2(0, PLANKS.position.y, minf(1.0, (f[1] as Vector3).length() / 0.85), PLANKS.size.y))
	for x: float in [1.3, 2.3]:  # beside the frame of the door
		_quad("cellar", Vector3(x, 1.9, -2.495), Vector3(0.09 if x < 2.0 else 0.05, 0, 0), Vector3(0, low - 1.9, 0), null, Rect2(0.3, PLANKS.position.y, 0.1, PLANKS.size.y))
	for c: Vector3 in [Vector3(0.68, 0, -3.0), Vector3(1.31, 0, -2.47), Vector3(2.36, 0, -2.47)]:  # corner posts, none quite upright
		_bar("board_frame", Vector3(c.x + 0.02 * sin(c.x * 9.0), low, c.z), Vector3(c.x - 0.015, top + 0.06, c.z), 0.09, 0.09)
	# A roof of leftover boards, lower at the back, its edge uneven; the bulb hangs under it
	for i in 6:
		var x := 0.62 + i * 0.31
		var over := 0.05 * sin(i * 2.6 + 1.0)
		_bar("cellar", Vector3(x, 2.655 + 0.012 * (i % 2), -1.86 + over), Vector3(x + 0.02, 2.36, -4.6), 0.03, 0.315)
	_bar("board_frame", Vector3(0.5, 2.6, -1.98), Vector3(2.5, 2.6, -1.95), 0.08, 0.05)
	for x: float in [0.72, 2.3]:
		_bar("board_frame", Vector3(x, 2.05, -2.98 if x < 1.0 else -2.46), Vector3(x, 2.58, -2.0), 0.05, 0.05)

func _posts() -> void:  # by the road on the left: the notice board and the mailboxes
	for p: Array in [[Vector3(-1.27, 0, -1.86), 2.12, 0.03], [Vector3(-1.36, 0, -1.02), 2.2, -0.04], [Vector3(-1.5, 0, -2.42), 1.86, 0.05], [Vector3(-1.5, 0, -3.1), 1.95, -0.03]]:
		var foot: Vector3 = p[0]
		_bar("board_frame", foot + Vector3(0, _ground - 0.1, 0), foot + Vector3(p[2], p[1], 0), 0.09, 0.08)
	for y: float in [1.05, 1.98]:
		_bar("cellar", Vector3(-1.4, y, -0.92), Vector3(-1.29, y + 0.03, -1.98), 0.11, 0.025)
	for y: float in [1.12, 1.55]:
		_bar("cellar", Vector3(-1.56, y + 0.02, -2.38), Vector3(-0.92, y, -3.06), 0.11, 0.025)

# Every board above is a mesh of its own; three lamps draw their shadows of it. One mesh per picture instead.
func _one_mesh(first: int) -> void:
	var by := {}
	for n: Node in get_children().slice(first):
		for m: MeshInstance3D in ([n] if n is MeshInstance3D else n.get_children()):
			if not by.has(m.material_override):
				by[m.material_override] = _st()
			(by[m.material_override] as SurfaceTool).append_from(m.mesh, 0, m.transform if m == n else (n as Node3D).transform * m.transform)
		n.free()
	for m: Material in by:
		_mesh(by[m], m, null)

func _block() -> void:  # the name of the game on a concrete beam somebody dragged across the road
	var b: Dictionary = _cfg["block"]
	var n := _group(Vector3(b["at"][0], _ground + 0.2, b["at"][1]), float(b["yaw"]), -1.4)
	_box("step_front", Vector3(0, 0, -0.16), Vector3(2.6, 0.45, 0.3), n)
	_quad("beam", Vector3(-1.3, 0.225, 0.0), Vector3(2.6, 0, 0), Vector3(0, -0.45, 0), n)

func _mailboxes() -> void:
	super()
	for n: Node3D in mail.get_children().filter(func(c: Node) -> bool: return c is Node3D and c.position.y < -1.2):
		n.position.y += _ground + 0.04  # the leaflets trodden into the floor: here into the mud

func _entrance() -> void:  # "quit": the bike you came on
	var b: Dictionary = _cfg["bike"]
	var bike: Node3D = RaidVehicle.build("bike")
	bike.position = Vector3(b["at"][0], _ground, b["at"][1])
	bike.rotation_degrees.y = float(b["yaw"])
	add_child(bike)

func _stairs_up() -> void:
	pass

func _steps_down() -> void:
	pass

func animate(t: float) -> void:
	super(t)
	_grow(clampf(t - _was_t, 0.0, 0.1))
	_was_t = t
	if _red == null:
		return
	var m: Dictionary = _cfg["mast"]
	_red.emission_energy_multiplier = float(m["glow"]) if fmod(t, float(m["blink"])) < float(m["blink"]) * float(m["lit"]) else 0.0
