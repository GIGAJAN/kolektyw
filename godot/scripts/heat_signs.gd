# How suspicious the neighbours are, seen in the cellar itself instead of on a strip (#683). Levels 0..3 are heat_logic.gd mood():
#   0 nothing; 1 a woman's legs stop at a window now and then, a note under the yard door, a scrap stuck behind the bars;
#   2 the caretaker's boots and his torch sweeping the den, chalk on the yard door; 3 a man crouches at the window and stays,
#   his beam stays in, a blue car lamp turns outside, a second note, somebody tries the yard door.
# Hangs on whatever cellar is there: the windows come from the layout data ("win_back..."), the door is the PlaceDoor node.
# What is seen at a moment is a pure function of level and time (at()), so tests and screenshots can hold any moment.
# Numbers: data/heat_signs.json. Pictures: heat_signs_art.gd, baked to materials/heat/.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const HeatLogic := preload("res://scripts/heat_logic.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const Caption := preload("res://scripts/world_caption.gd")
const GLASS := preload("res://shaders/heat_window.gdshader")
const BEAM := preload("res://materials/title/beam_spot.png")
const DIR := "res://materials/heat/"
const LAYOUT := "res://data/cellar/layout.json"

var level := -1
var windows: Array[Vector3] = []      # the middle of each window, on the pane; they look to +x
var glass: Array[MeshInstance3D] = []
var beam: SpotLight3D
var blue: SpotLight3D
var chalk: MeshInstance3D
var slip: MeshInstance3D
var crack: MeshInstance3D
var spill: MeshInstance3D
var notes := {}                       # id -> Node3D
var caption: Caption

var _gs: Node
var _cfg: Dictionary
var _t := 0.0
var _held := false
var _said_for := 0.0
var _visit := -1                      # which visit at the window the sound hook was called for
var _tugs := -1

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # lights and pictures are set per drawn frame (#701)
	_gs = get_node("/root/GameState")
	_cfg = GameData.load_data("heat_signs")["HEAT_SIGNS"]
	_find_windows()
	_build_windows()
	_build_lights()
	_build_door()
	refresh(false)

# ---- what is seen when (pure) ----

# {"windows": [{who, x, torch}...], "beam": window or -1, "yaw", "pitch", "blue": 0..1, "turn": 0..1, "tug": 0..1}
static func at(lv: int, t: float, cfg: Dictionary, count: int) -> Dictionary:
	var l: Dictionary = cfg["levels"][lv]
	var out := {"windows": [], "beam": -1, "yaw": 0.0, "pitch": 0.0, "blue": 0.0, "turn": 0.0, "tug": 0.0, "visit": -1, "jerk": -1}
	for i in count:
		out["windows"].append({"who": "", "x": 0.0, "torch": false})
	if count > 0 and l.has("walk"):
		var w: Dictionary = l["walk"]
		var u := t - float(w["first"])
		if u >= 0.0:
			var turn := int(u / float(w["every"]))
			var i := turn % count
			u = fposmod(u, float(w["every"]))
			var come := float(w["come"])
			var stay := float(w["stay"])
			if u < come * 2.0 + stay:
				out["visit"] = turn
				var x := 0.0
				if u < come:
					x = -1.0 + u / come
				elif u > come + stay:
					x = (u - come - stay) / come
				var stands := u >= come and u <= come + stay
				var lit: bool = w.get("beam", false) and stands
				out["windows"][i] = {"who": w["who"], "x": x, "torch": lit}
				if lit:
					var b: Dictionary = cfg["beam"]
					var s := (u - come) / float(b["sweepSeconds"]) * TAU
					out["beam"] = i
					out["yaw"] = -cos(s) * float(b["sweepYaw"])
					out["pitch"] = lerpf(float(b["sweepPitch"][0]), float(b["sweepPitch"][1]), 0.5 + 0.5 * sin(s * 0.63 + 0.4))
	if count > 0 and l.has("watcher"):
		var i := mini(int(l["watcher"]), count - 1)
		var b: Dictionary = cfg["beam"]
		out["windows"][i] = {"who": "watcher", "x": 0.0, "torch": true}
		out["beam"] = i
		out["yaw"] = float(b["stayYaw"]) + (sin(t * 1.9) + sin(t * 4.3) * 0.5) * float(b["tremor"])
		out["pitch"] = float(b["stayPitch"]) + sin(t * 2.7 + 1.0) * float(b["tremor"])
		var j := int(l.get("stands", -1))
		if j >= 0 and j < count and j != i:
			out["windows"][j] = {"who": "boots", "x": 0.0, "torch": false}
	if l.has("blue"):
		var b: Dictionary = l["blue"]
		var u := t - float(b["first"])
		if u >= 0.0 and fposmod(u, float(b["every"])) < float(b["lasts"]):
			var turn := fposmod(u, float(b["turn"])) / float(b["turn"])  # a turning lamp: it comes round, sweeps over, goes dark
			out["turn"] = turn
			out["blue"] = maxf(0.0, sin(minf(1.0, turn / 0.6) * PI))
	if l.has("tug"):
		var g: Dictionary = l["tug"]
		var u := t - float(g["first"])
		if u >= 0.0:
			var n := int(u / float(g["every"]))
			u = fposmod(u, float(g["every"]))
			var jerks: Array = g["jerks"]
			for k in jerks.size():
				var d := (u - float(jerks[k])) / float(g["each"])
				if d >= 0.0 and d <= 1.0:
					out["tug"] = sin(d * PI)
					out["jerk"] = n * jerks.size() + k
	return out

# ---- the level ----

# Reads Heat again; `aloud`: a new level is also said in one line at the bottom, never as a number.
func refresh(aloud := true) -> void:
	var now := int(HeatLogic.mood(roundf(HeatLogic.heat_of(_gs)))["tier"])
	if now == level:
		return
	var was := level
	level = now
	_t = 0.0
	_visit = -1
	_tugs = -1
	var l: Dictionary = _cfg["levels"][level]
	chalk.visible = bool(l["chalk"])
	slip.visible = bool(l["slip"]) and not windows.is_empty()
	for id: String in notes:
		var on: bool = (l["notes"] as Array).has(id)
		(notes[id] as Node3D).visible = on
		(notes[id].get_node("Read") as InteractableScript).enabled = on
	if aloud and (now > was or now == 0):
		say(String(_cfg["say"][level]) if now > 0 else String(_cfg["sayCalm"]))
	_show(at(level, _t, _cfg, windows.size()))

func _process(delta: float) -> void:
	refresh()
	if _said_for > 0.0:
		_said_for -= delta
		if _said_for <= 0.0:
			caption.visible = false
	if _held:
		return
	_t += delta
	_show(at(level, _t, _cfg, windows.size()))

# tools/shot.gd and the test: stop at this second of the level.
func hold(t: float) -> void:
	refresh(false)
	_held = true
	_t = t
	_show(at(level, t, _cfg, windows.size()))

func say(text: String) -> void:
	if caption == null:
		caption = Caption.new()
		add_child(caption)
		caption.setup(_cfg["caption"])
	caption.write("", "", text)
	caption.visible = true
	_said_for = float(_cfg["saySeconds"])

func _show(s: Dictionary) -> void:
	for i in glass.size():
		var w: Dictionary = s["windows"][i]
		var m := glass[i].material_override as ShaderMaterial
		glass[i].visible = w["who"] != "" or float(s["blue"]) > 0.0
		m.set_shader_parameter("who", 1.0 if w["who"] != "" else 0.0)
		if w["who"] != "":
			m.set_shader_parameter("figure", load(DIR + String(w["who"]) + ".png"))
			m.set_shader_parameter("shift", float(w["x"]) * 0.95)
		m.set_shader_parameter("torch_k", 1.0 if w["torch"] else 0.0)
		if w["torch"]:
			m.set_shader_parameter("torch", _v2(_cfg["torchAt"][w["who"]]))
		m.set_shader_parameter("blue", s["blue"])
		m.set_shader_parameter("blue_from", s["turn"])
	var lit := int(s["beam"])
	beam.visible = lit >= 0
	if lit >= 0:
		var where: Vector2 = _v2(_cfg["torchAt"][s["windows"][lit]["who"]])
		beam.position = _on_window(lit, where) + Vector3(float(_cfg["beam"]["inside"]), 0.0, 0.0)
		beam.rotation_degrees = Vector3(s["pitch"], -90.0 + float(s["yaw"]), 0.0)
	blue.visible = float(s["blue"]) > 0.01
	if blue.visible:
		blue.light_energy = float(_cfg["blue"]["energy"]) * float(s["blue"])
		blue.rotation_degrees = Vector3(4.0, -90.0 + lerpf(50.0, -50.0, float(s["turn"])), 0.0)
	var pull := float(s["tug"])
	crack.visible = pull > 0.02
	crack.scale.z = maxf(0.05, pull)
	spill.visible = level == 3
	if int(s["visit"]) >= 0 and int(s["visit"]) != _visit:
		_visit = int(s["visit"])
		if level == 1:
			_sound_neighbour_stops()
		else:
			_sound_caretaker_looks_in()
	if int(s["jerk"]) >= 0 and int(s["jerk"]) != _tugs:
		_tugs = int(s["jerk"])
		_sound_door_tried()

# ---- where a sound will start (#689 fills these in; nothing is heard yet) ----

func _sound_neighbour_stops() -> void:      # level 1: slippers on gravel that stop at the window
	pass

func _sound_caretaker_looks_in() -> void:   # level 2: heavy steps, a cough, the click of a torch
	pass

func _sound_door_tried() -> void:           # level 3: one jerk at the yard door
	pass

# ---- building ----

static func _v2(a: Array) -> Vector2:
	return Vector2(a[0], a[1])

# The panes of the slot windows in the west wall: thin boxes called "win_back..." in the hand-written layout.
func _find_windows() -> void:
	if not FileAccess.file_exists(LAYOUT):
		return
	var lay := JSON.parse_string(FileAccess.get_file_as_string(LAYOUT)) as Dictionary
	for s: Dictionary in lay["solids"]:
		if String(s["id"]).begins_with("win_back"):
			var a: Array = s["a"]
			var b: Array = s["b"]
			windows.append(Vector3(float(b[0]) + float(_cfg["window"]["normal"]), (float(a[1]) + float(b[1])) * 0.5, (float(a[2]) + float(b[2])) * 0.5))

# A place on window i, 0..1 from its left upper corner as seen from inside.
func _on_window(i: int, uv: Vector2) -> Vector3:
	return windows[i] + Vector3(0.0, (0.5 - uv.y) * 0.45, (0.5 - uv.x) * 1.0)

func _quad(size: Vector2, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	m.mesh = q
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

func _picture(n: String, cut := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(DIR + n + ".png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.9
	m.metallic_specular = 0.1
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR if cut else BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _build_windows() -> void:
	for w in windows:
		var m := ShaderMaterial.new()
		m.shader = GLASS
		m.set_shader_parameter("texels", _v2(_cfg["window"]["texels"]))
		m.set_shader_parameter("c_torch", Palette.FLASHLIGHT)
		m.set_shader_parameter("c_blue", Palette.GUARD_ARMBAND)
		var g := _quad(Vector2(1.0, 0.45), m)
		g.position = w
		g.rotation.y = PI / 2.0
		glass.append(g)
	var s: Dictionary = _cfg["slip"]
	slip = _quad(_v2(s["size"]), _picture("slip"))
	if not windows.is_empty():
		slip.position = windows[mini(int(s["window"]), windows.size() - 1)] + Vector3(0.012, float(s["at"][1]), -float(s["at"][0]))
	slip.rotation = Vector3(0.0, PI / 2.0, deg_to_rad(float(s["tilt"])))

func _spot(cfg: Dictionary, c: Color) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = c
	l.light_energy = float(cfg["energy"])
	l.spot_range = float(cfg["range"])
	l.spot_angle = float(cfg["angle"])
	l.spot_attenuation = float(cfg["attenuation"])
	l.light_specular = 0.0
	l.visible = false
	add_child(l)
	return l

func _build_lights() -> void:
	beam = _spot(_cfg["beam"], Palette.TORCH_BULB)
	beam.light_projector = BEAM
	beam.shadow_enabled = true    # the bars of the window go over the whole den
	beam.shadow_bias = 0.02
	beam.shadow_blur = 0.3
	blue = _spot(_cfg["blue"], Palette.GUARD_ARMBAND)
	if not windows.is_empty():
		var middle := Vector3.ZERO
		for w in windows:
			middle += w / windows.size()
		blue.position = middle + Vector3(0.25, 0.0, 0.0)

# The yard door: its node stands in the middle of the leaf; the leaf looks to -x, down the stairs.
func _build_door() -> void:
	var d: Dictionary = _cfg["door"]
	var door := get_parent()
	while door != null and door.get_node_or_null("PlaceDoor01") == null:
		door = door.get_parent()
	var leaf := Node3D.new()
	leaf.name = "YardDoor"
	add_child(leaf)
	if door != null:
		leaf.position = (door.get_node("PlaceDoor01") as Node3D).position
	leaf.rotation.y = -PI / 2.0   # its own +z now looks into the stairs, +x along the leaf
	chalk = _quad(_v2(d["chalk"]["size"]), _picture("chalk"), leaf)
	chalk.position = Vector3(d["chalk"]["at"][0], d["chalk"]["at"][1], float(d["gap"]))
	# Somebody pulls: the leaf gives a finger's width and torchlight from outside cuts in along the lock side
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = Palette.FLASHLIGHT
	crack = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.016, float(d["height"]) * 0.96, 0.03)
	crack.mesh = box
	crack.material_override = light
	crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaf.add_child(crack)
	crack.position = Vector3(-float(d["width"]) * 0.5, 0.0, float(d["gap"]))
	var on_floor := _picture("spill", false)
	on_floor.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spill = _quad(Vector2(float(d["width"]), float(d["spill"])), on_floor, leaf)
	spill.rotation.x = -PI / 2.0
	spill.position = Vector3(0.0, float(d["below"]), float(d["spill"]) * 0.5 + 0.01)
	for id: String in _cfg["notes"]:
		var n: Dictionary = _cfg["notes"][id]
		var node := Node3D.new()
		node.name = "Note_" + id
		leaf.add_child(node)
		node.position = Vector3(float(n["at"][1]), float(d["below"]) + 0.006, -float(n["at"][0]))
		node.rotation.y = deg_to_rad(float(n["yaw"]) - 90.0)
		var paper := _quad(_v2(n["size"]), _picture(id), node)
		paper.rotation.x = -PI / 2.0
		var it := InteractableScript.new()
		it.name = "Read"
		it.prompt_text = "Przeczytaj kartkę"
		it.add_box(Vector3(float(n["size"][0]), 0.05, float(n["size"][1])))
		it.used.connect(say.bind(String(n["say"])))
		notes[id] = node
		node.add_child(it)
