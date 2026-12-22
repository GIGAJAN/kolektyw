# Exit markers (#321, port of src/raid/exitMarkers.js): while the player HOLDS the "exit_markers" key (X) a small label floats over
# each way out of the place, "Wyjazd: rower · 42 m". Exits = every PlaceDoor in the scene (the vehicle's door among them) and the
# RaidRun vehicle if no door stands by it. The game's font in fat pixels with a hard black edge (hud_pixel.gd) and a small worn
# chevron under it that points down at the exit; visible through walls, hidden when off-screen: no neon, no glow (moodboard,
# Raid HUD). Add one ExitMarkers node to any place that has a RaidRun.
extends "res://scripts/hud_pixel.gd"

const VEHICLE_NAMES := {"bike": "rower", "car": "auto"}
const VEHICLE_NEAR := 5.0  # a door this close to the RaidRun vehicle is the vehicle's own door
const LIFT := Vector3(0, 0.9, 0)  # label floats this high above the exit's anchor

var _exits: Array = []  # [{node: Node3D, name: String}]
var _labels: Array[Label] = []
var _chevrons: Control   # one drawing under the labels, for all of them
# "#" = paper, "o" = worn darker paper; the black edge is drawn around them.
const CHEVRON := ["##.....##", ".##...#o.", "..##.##..", "...o##...", "....#...."]

# "Wyjazd: rower · 42 m" (distance rounded to whole metres).
static func marker_text(exit_name: String, metres: float) -> String:
	return "Wyjazd: %s · %d m" % [exit_name, int(round(metres))]

func _ready() -> void:
	name = "ExitMarkers"
	layer = 2
	_chevrons = Control.new()
	_chevrons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chevrons.draw.connect(_draw_chevrons)
	add_child(_chevrons)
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
		var l := words(Palette.TEXT_PAPER)
		l.visible = false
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
	_chevrons.visible = held
	if held:
		_chevrons.queue_redraw()
	for i in _exits.size():
		var l := _labels[i]
		if not held or cam == null:
			l.visible = false
			continue
		var at: Vector3 = _exits[i]["pos"] + LIFT
		var from := player.global_position if player != null else cam.global_position
		var text := marker_text(String(_exits[i]["name"]), Vector2(from.x - at.x, from.z - at.z).length())
		if cam.is_position_behind(at):
			l.visible = false
			continue
		var p := cam.unproject_position(at)
		l.visible = Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).has_point(p)
		var at_unit := units(p)
		put(l, text, at_unit.x, at_unit.y - 8.0)

func _draw_chevrons() -> void:
	for l in _labels:
		if not l.visible:
			continue
		var from := l.position + Vector2(floorf(l.size.x * 0.5) - 4.0, l.size.y + 1.0)
		for black in [true, false]:
			for y in CHEVRON.size():
				for x in String(CHEVRON[y]).length():
					var c: String = CHEVRON[y][x]
					if c == ".":
						continue
					var at := from + Vector2(x, y)
					if black:
						_chevrons.draw_rect(Rect2(at - Vector2.ONE, Vector2(3, 3)), Palette.NEAR_BLACK)
					else:
						_chevrons.draw_rect(Rect2(at, Vector2.ONE), Palette.TEXT_PAPER if c == "#" else Palette.PAPER)
