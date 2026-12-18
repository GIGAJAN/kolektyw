# Exit markers (#321, port of src/raid/exitMarkers.js): while the player HOLDS the "exit_markers" key (X) a small label floats over
# each way out of the place, "Wyjazd: rower · 42 m". Exits = every PlaceDoor in the scene (the vehicle's door among them) and the
# RaidRun vehicle if no door stands by it. Paper text with a soft dark shadow, visible through walls, hidden when off-screen:
# no arrows, no neon (moodboard, Raid HUD). Add one ExitMarkers node to any place that has a RaidRun.
extends CanvasLayer

const PaletteScript := preload("res://scripts/palette.gd")
const VEHICLE_NAMES := {"bike": "rower", "car": "auto"}
const VEHICLE_NEAR := 5.0  # a door this close to the RaidRun vehicle is the vehicle's own door
const LIFT := Vector3(0, 0.9, 0)  # label floats this high above the exit's anchor

var _exits: Array = []  # [{node: Node3D, name: String}]
var _labels: Array[Label] = []
var _font: SystemFont

# "Wyjazd: rower · 42 m" (distance rounded to whole metres).
static func marker_text(exit_name: String, metres: float) -> String:
	return "Wyjazd: %s · %d m" % [exit_name, int(round(metres))]

func _ready() -> void:
	name = "ExitMarkers"
	layer = 2
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])
	_collect()

func _collect() -> void:
	var scene := get_parent()
	var run := scene.get_node_or_null("RaidRun") as Node3D
	var vname := ""
	var vpos := Vector3.ZERO
	if run != null:
		vname = String(VEHICLE_NAMES.get(String(run.get("vehicle_kind")), "wyjście"))
		vpos = run.get("vehicle_position")
	var vehicle_has_door := false
	for d in _doors(scene):
		var n := "drzwi"
		if run != null and (d as Node3D).global_position.distance_to(vpos) < VEHICLE_NEAR:
			n = vname
			vehicle_has_door = true
		_exits.append({"node": d, "pos": (d as Node3D).global_position, "name": n})
	if run != null and not vehicle_has_door:
		_exits.append({"node": run, "pos": vpos + Vector3(0, 0.5, 0), "name": vname})
	for e in _exits:
		var l := Label.new()
		l.add_theme_font_override("font", _font)
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_color", PaletteScript.TEXT_PAPER)
		l.add_theme_color_override("font_shadow_color", Color(PaletteScript.PANEL_DARK, 0.85))
		l.add_theme_constant_override("shadow_offset_x", 2)
		l.add_theme_constant_override("shadow_offset_y", 2)
		l.add_theme_constant_override("shadow_outline_size", 4)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.visible = false
		add_child(l)
		_labels.append(l)

func _doors(node: Node) -> Array:
	var out := []
	for c in node.get_children():
		if c.get_script() != null and String(c.get_script().resource_path).ends_with("place_door.gd"):
			out.append(c)
		out.append_array(_doors(c))
	return out

func _process(_delta: float) -> void:
	var held := InputMap.has_action("exit_markers") and Input.is_action_pressed("exit_markers")
	var cam := get_viewport().get_camera_3d()
	var player := get_tree().get_first_node_in_group("player") as Node3D
	for i in _exits.size():
		var l := _labels[i]
		if not held or cam == null:
			l.visible = false
			continue
		var at: Vector3 = _exits[i]["pos"] + LIFT
		var from := player.global_position if player != null else cam.global_position
		l.text = marker_text(String(_exits[i]["name"]), Vector2(from.x - at.x, from.z - at.z).length())
		if cam.is_position_behind(at):
			l.visible = false
			continue
		var p := cam.unproject_position(at)
		l.visible = Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).has_point(p)
		l.position = p - l.size * 0.5
