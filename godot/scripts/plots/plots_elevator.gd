# The space elevator on the allotments (#831). The rules, the board, the prices and the saved stage are the courtyard's own
# (elevator_site.gd, elevator_panel.gd, elevator_logic.gd): both places show the same stage. This adds what is different here: the look
# (tools/build_plots_elevator.gd), the bench where you hand things in, colliders and lights from data/plots/elevator.json.
# Called by plots_site.gd. F6 steps through the stages in debug builds, as in the courtyard.
extends "res://scripts/elevator_site.gd"

const LOOK := preload("res://places/plots/elevator_look.scn")

var light: Light3D  # the one that burns now: the lantern on the bench, or from the power stage on the bulb on the pole

var lit := true:  # from dusk to dawn (plots_daylight.gd, #979)
	set(on):
		lit = on
		_apply()

var _cfg: Dictionary
var _lantern: OmniLight3D
var _work: SpotLight3D
var _glow := {}       # name in the look -> its shining material
var _saved := 0       # the stage in the save when it was last looked at
var _t := 0.0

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
	_lamp(_work, "WorkLamp", l["work"])
	_work.basis = Basis.looking_at(_v(l["work"]["aim"]) - _v(l["work"]["at"]))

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

func _ready() -> void:
	super()
	_saved = _stage_in_save()

func _station() -> Dictionary:
	return {"at": _v(_cfg["station"]["at"]), "box": _v(_cfg["station"]["box"])}

func _finished_text() -> String:
	return String(_cfg["station"]["done"])

func _apply() -> void:
	super()
	var power := stage >= int(_cfg["lights"]["work"]["from"])
	light = _work if power else _lantern
	_work.visible = power and lit
	_lantern.visible = not power and lit
	(_glow["LanternLit"] as StandardMaterial3D).emission_enabled = not power and lit
	for title: String in ["Stage3_LampLit", "Stage5_WindowLit"]:
		(_glow[title] as StandardMaterial3D).emission_enabled = lit

func _stage_in_save() -> int:
	var gs := get_node_or_null("/root/GameState")
	return clampi(int(gs.state["elevator"]["stage"]), 0, LAST_STAGE) if gs != null else stage

func _process(delta: float) -> void:
	_t += delta
	var w: Dictionary = _cfg["lights"]["warning"]
	var on := fmod(_t, float(w["blink"])) < float(w["blink"]) * float(w["lit"])
	(_glow["Stage6_LampLit"] as StandardMaterial3D).emission_energy_multiplier = float(w["glow"]) if on else 0.0
	# A friend in the room finished a stage: it stands here too, without going out and in. Your own shows when the board closes.
	var now := _stage_in_save()
	if now != _saved and not panel.get("is_open"):
		_saved = now
		set_stage(now)
