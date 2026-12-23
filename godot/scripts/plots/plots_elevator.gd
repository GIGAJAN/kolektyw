# The space elevator on the allotments (#831). The rules, the board, the prices and the saved stage are the courtyard's own
# (elevator_site.gd, elevator_panel.gd, elevator_logic.gd): both places show the same stage. This adds what is different here: the look
# (tools/build_plots_elevator.gd), the bench where you hand things in, colliders and lights from data/plots/elevator.json.
# Called by plots_site.gd. F6 steps through the stages in debug builds, as in the courtyard.
extends "res://scripts/elevator_site.gd"

const Lever := preload("res://scripts/elevator_lever.gd")
const Ending := preload("res://scripts/elevator_ending.gd")
const Aftermath := preload("res://scripts/elevator_aftermath.gd")
const Flown := preload("res://scripts/plots/plots_elevator_flown.gd")

const LOOK := preload("res://places/plots/elevator_look.scn")
const SHADOWS := preload("res://scripts/plots/plots_layers.gd").ELEVATOR  # own render layer: only it throws its lamp's shadow (#1001)

var light: Light3D  # the one that burns now: the lantern on the bench, or from the power stage on the bulb on the pole

var lit := true:  # from dusk to dawn (plots_daylight.gd, #979)
	set(on):
		lit = on
		_apply()

var _cfg: Dictionary
var _lantern: OmniLight3D
var _work: SpotLight3D
var _glow := {}       # name in the look -> its shining material
var _t := 0.0
var _lever: Node3D  # there once the last stage stands (#867)
var _gone := false  # the capsule has left
var _flown: Flown   # how the plot looks then (#868), from the end of the film on

static func build(site: Node3D) -> void:
	var s: Node3D = new()
	s.name = "ElevatorSite"
	s._cfg = GameData.load_data("plots/elevator")
	s.position = Vector3(s._cfg["at"][0], 0, s._cfg["at"][1])
	s._parts_of_it()
	site.add_child(s)

# Before _ready: elevator_site.gd looks for "Look" and "Colliders" there.
func _parts_of_it() -> void:
	var look := LOOK.instantiate()
	look.name = "Look"
	add_child(look)
	for g: GeometryInstance3D in look.find_children("*", "GeometryInstance3D", true, false):
		g.layers |= SHADOWS
	for title: String in ["LanternLit", "Stage3_LampLit", "Stage5_WindowLit", "Stage6_LampLit"]:
		_glow[title] = (look.get_node(title) as MeshInstance3D).mesh.surface_get_material(0)
	var colliders := Node3D.new()
	colliders.name = "Colliders"
	add_child(colliders)
	for b: Dictionary in _cfg["bodies"]:
		var box := BoxShape3D.new()
		box.size = _v(b["box"])
		var shape := CollisionShape3D.new()
		shape.shape = box
		var body := StaticBody3D.new()
		body.name = String(b["name"])
		body.position = _v(b["at"])
		body.rotation_degrees.y = float(b.get("ry", 0.0))
		body.set_meta("from_stage", int(b["from"]))
		body.add_child(shape)
		colliders.add_child(body)
	var l: Dictionary = _cfg["lights"]
	_lantern = OmniLight3D.new()
	_lantern.omni_range = float(l["lantern"]["range"])
	_lantern.omni_attenuation = float(l["lantern"]["attenuation"])
	_lamp(_lantern, "Lantern", l["lantern"])
	_work = SpotLight3D.new()
	_work.spot_range = float(l["work"]["range"])
	_work.spot_attenuation = float(l["work"]["attenuation"])
	_work.spot_angle = float(l["work"]["angle"])
	_work.shadow_enabled = true  # the lattice draws its shadow over the mud
	_work.shadow_caster_mask = SHADOWS
	_lamp(_work, "WorkLamp", l["work"])
	_work.basis = Basis.looking_at(_v(l["work"]["aim"]) - _v(l["work"]["at"]))

func _ready() -> void:
	super()
	var net := get_node_or_null("/root/Net")
	if net != null:
		net.state_sync.launch_started.connect(on_launch_started)

func _lamp(node: Light3D, title: String, c: Dictionary) -> void:
	node.name = title
	node.position = _v(c["at"])
	node.light_color = _color(c["color"])
	node.light_energy = float(c["energy"])
	node.light_specular = 0.0
	node.distance_fade_enabled = true
	node.distance_fade_begin = 45.0
	node.distance_fade_length = 4.0
	node.distance_fade_shadow = 14.0  # from the far ends nobody can tell the shadow, and it costs 60 draw calls
	add_child(node)

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func _color(title: String) -> Color:
	return (PaletteScript as GDScript).get_script_constant_map()[title]

func _station() -> Dictionary:
	return {"at": _v(_cfg["station"]["at"]), "box": _v(_cfg["station"]["box"])}

func _finished_text() -> String:
	return String(_cfg["station"]["done"])

func _apply() -> void:
	super()
	var power := built_stage() >= int(_cfg["lights"]["work"]["from"])
	light = _work if power else _lantern
	_finale()
	var dead := _flown != null  # the work lamp is off for good once it has flown (#868)
	_work.visible = power and lit and not dead
	_lantern.visible = not power and lit
	(_glow["LanternLit"] as StandardMaterial3D).emission_enabled = not power and lit
	for title: String in ["Stage3_LampLit", "Stage5_WindowLit"]:
		(_glow[title] as StandardMaterial3D).emission_enabled = lit and not (dead and title == "Stage3_LampLit")

# The last stage brings the lever (#867); once the capsule has left, the mast stands without it.
func _finale() -> void:
	_gone = _launched()
	var done := built_stage() >= LAST_STAGE
	if done and _lever == null:
		_lever = Lever.new()
		var e: Dictionary = GameData.load_data("ending")
		_lever.setup(e["lever"], e["prompt"])
		_lever.pulled.connect(_launch)
		add_child(_lever)
	elif not done and _lever != null:
		_lever.free()
		_lever = null
	if _lever != null and _gone:
		_lever.pull_down(true)
	if _gone or get_parent().has_node("Ending"):  # during the film a copy of it flies
		for title: String in ["Stage6_Launch", "Stage6_LampLit"]:
			(get_node("Look/" + title) as Node3D).visible = false
	if _is_flown() and _flown == null:
		_flown = Flown.new()
		add_child(_flown)
		_flown.setup(get_node("Look/Stage4_Tether") as MeshInstance3D)
	elif not _is_flown() and _flown != null:
		_flown.undo()
		_flown.free()
		_flown = null

func _is_flown() -> bool:
	return _launched() and built_stage() >= LAST_STAGE and not get_parent().has_node("Ending")

func _launched() -> bool:
	var gs := get_node_or_null("/root/GameState")
	return gs != null and Elevator.is_launched(gs)

func _launch() -> void:
	if get_parent().has_node("Ending") or panel.get("is_open"):
		return
	_lever.pull_down()
	var net := get_node_or_null("/root/Net")
	if net != null and net.online:
		net.state_sync.ask_launch()  # the host says when, for everybody at once
	else:
		Ending.start(self)

# A room's launch (#868), heard by everybody who stands here. Whatever you have open is put away. If the host is among
# those watching, his night passes now, under the film.
func on_launch_started() -> void:
	if get_parent().has_node("Ending") or _lever == null and built_stage() < LAST_STAGE:
		return
	if panel.get("is_open"):
		panel.call("close")
	for n: Node in get_parent().find_children("*", "", true, false):
		var open: Variant = n.get("is_open")  # some have a method of this name instead
		if open is bool and open and n.has_method("close"):
			n.call("close")
	var menu := get_node_or_null("/root/Menu")
	if menu != null and menu.get("_mode") == "pause":
		menu.call("_close")
	if _lever != null:
		_lever.pull_down()
	var net := get_node_or_null("/root/Net")
	if net != null and net.is_host:
		Aftermath.to_dawn(get_node("/root/GameState"), get_node_or_null("/root/WorldClock"))
	Ending.start(self, true)
	_apply()

# After the finale (elevator_ending.gd): show how it stands now.
func refresh() -> void:
	_apply()

func _process(delta: float) -> void:
	super(delta)  # a friend's finished stage
	if not get_parent().has_node("Ending") and (_launched() != _gone or _is_flown() != (_flown != null)):
		_apply()  # a friend pulled it, or another save was loaded
	_t += delta
	var w: Dictionary = _cfg["lights"]["warning"]
	var on := fmod(_t, float(w["blink"])) < float(w["blink"]) * float(w["lit"])
	(_glow["Stage6_LampLit"] as StandardMaterial3D).emission_energy_multiplier = float(w["glow"]) if on else 0.0
