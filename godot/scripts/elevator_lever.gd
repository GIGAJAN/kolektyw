# The lever that launches the capsule (#867): a worn knife-switch on a post of rusty iron at the elevator's foot, built here
# from small boxes with mottled vertex colours. plots_elevator.gd puts it up when the last stage stands; E pulls it once.
# Numbers: data/ending.json "lever" (the place in the elevator's own frame, the time of the pull).
extends Node3D

const Pal := preload("res://scripts/palette.gd")
const InteractableScript := preload("res://scripts/interactable.gd")

const UP := 8.0      # degrees of the arm from upright, towards you: standing in the jaws = off
const DOWN := 125.0  # pulled down

signal pulled

var it: Node             # the Interactable
var arm: Node3D
var is_down := false

var _cfg: Dictionary
var _rng := RandomNumberGenerator.new()
static var _mat: StandardMaterial3D
var _iron := {}  # parent -> SurfaceTool: the post is one mesh, the arm another (two draw calls)

func setup(cfg: Dictionary, prompt: String) -> void:
	_cfg = cfg
	name = "Lever"
	_rng.seed = 867
	position = Vector3(cfg["at"][0], cfg["at"][1], cfg["at"][2])
	rotation_degrees.y = float(cfg["ry"])
	# the post: a length of rail set in a lump of concrete, a plate, two copper jaws and the cable going off
	_box(self, Vector3(0, 0.06, 0), Vector3(0.46, 0.12, 0.42), Pal.CONCRETE_DARK, Pal.CONCRETE)
	_box(self, Vector3(0, 0.52, -0.05), Vector3(0.1, 0.82, 0.1), Pal.RUST, Pal.STEEL_DARK)
	_box(self, Vector3(0, 1.02, -0.02), Vector3(0.34, 0.44, 0.07), Pal.OIL_GREEN_DARK, Pal.RUST)
	for x: float in [-0.09, 0.09]:
		_box(self, Vector3(x, 1.16, 0.045), Vector3(0.04, 0.09, 0.07), Pal.RUST, Pal.COPPER.darkened(0.3))
		_box(self, Vector3(x, 0.9, 0.035), Vector3(0.06, 0.05, 0.05), Pal.STEEL_DARK, Pal.NEAR_BLACK)
	for y: float in [0.8, 1.2]:
		for x: float in [-0.14, 0.14]:
			_box(self, Vector3(x, y, 0.02), Vector3(0.028, 0.028, 0.02), Pal.STEEL_DARK, Pal.RUST_BRIGHT)
	_box(self, Vector3(0.09, 0.45, -0.11), Vector3(0.045, 0.9, 0.045), Pal.NEAR_BLACK, Pal.COAL)
	arm = Node3D.new()
	arm.name = "Arm"
	arm.position = Vector3(0, 0.9, 0.08)
	add_child(arm)
	for x: float in [-0.09, 0.09]:  # two blades, a cross bar and the wooden grip
		_box(arm, Vector3(x, 0.2, 0.0), Vector3(0.028, 0.42, 0.02), Pal.STEEL_DARK, Pal.RUST)
	_box(arm, Vector3(0, 0.4, 0.0), Vector3(0.26, 0.05, 0.045), Pal.NEAR_BLACK, Pal.COAL)
	_box(arm, Vector3(0, 0.49, 0.0), Vector3(0.07, 0.14, 0.07), Pal.WOOD, Pal.WOOD_DARK)
	_box(arm, Vector3(0, 0.575, 0.0), Vector3(0.085, 0.04, 0.085), Pal.RUST, Pal.STEEL_DARK)
	arm.rotation_degrees.x = UP
	_finish()
	var body := StaticBody3D.new()
	body.name = "Solid"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.44, 1.25, 0.34)
	shape.shape = box
	body.position = Vector3(0, 0.62, 0)
	body.add_child(shape)
	add_child(body)
	it = InteractableScript.new()
	it.name = "Use"
	it.prompt_text = prompt
	it.max_distance = float(cfg["reach"])
	it.position = Vector3(0, 1.05, 0.16)
	it.add_box(Vector3(0.5, 0.8, 0.42))
	it.used.connect(_on_used)
	add_child(it)

func _on_used() -> void:
	if not is_down:
		pulled.emit()

# Back up: the copy of the allotments shows the pull again to somebody who was elsewhere (#1037).
func stand_up() -> void:
	is_down = false
	arm.rotation_degrees.x = UP

# Thrown down; `at_once`: it was pulled before you came.
func pull_down(at_once := false) -> void:
	if is_down:
		return
	is_down = true
	it.enabled = false
	it.get_child(0).set_deferred("disabled", true)
	if at_once:
		arm.rotation_degrees.x = DOWN
	else:
		var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(arm, "rotation_degrees:x", DOWN, float(_cfg["pullS"])).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)

# One iron piece: every face cut in squares, each corner between the two colours, so nothing is flat.
func _box(parent: Node3D, at: Vector3, size: Vector3, a: Color, b: Color) -> void:
	if not _iron.has(parent):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		_iron[parent] = s
	var st: SurfaceTool = _iron[parent]
	var h := size * 0.5
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = side
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := n.cross(u)
			var lu := size[(axis + 1) % 3]
			var lv := size[(axis + 2) % 3]
			var cu := clampi(ceili(lu / 0.06), 1, 8)
			var cv := clampi(ceili(lv / 0.06), 1, 14)
			var tone := PackedColorArray()
			for i in (cu + 1) * (cv + 1):
				tone.append(a.lerp(b, _rng.randf() if _rng.randf() > 0.45 else 0.0))
			var point := func(i: int, j: int) -> Vector3: return n * h[axis] + u * (lu * (float(i) / cu - 0.5)) + v * (lv * (float(j) / cv - 0.5))
			for i in cu:
				for j in cv:
					for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
						st.set_color(tone[(j + c.y) * (cu + 1) + i + c.x])
						st.set_normal(n)
						st.add_vertex(at + point.call(i + c.x, j + c.y))

func _finish() -> void:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.85
		_mat.metallic_specular = 0.2
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for parent: Node3D in _iron:
		var mi := MeshInstance3D.new()
		mi.mesh = (_iron[parent] as SurfaceTool).commit()
		mi.material_override = _mat
		parent.add_child(mi)
	_iron.clear()
