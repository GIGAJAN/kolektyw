# A steel ladder (port of src/raid/ladders.js): two rails and rungs every 0.3 m, plus the "[E] Wejdź / Zejdź po drabinie" spot.
# The rails have no collider so the player can step off at the top; player_ladder.gd holds the body on the climbing line.
#   Ladder.make(parent, base, top_y, face, exit)
#   base  = feet point on the climbing line at the bottom (x, z of the line, y of the ground)
#   top_y = world y of the walkway the ladder reaches;  face = horizontal unit vector from the climbing line to the rungs
#   exit  = world point (feet) on the walkway where you step off at the top
class_name Ladder
extends Node3D

const RUNG_GAP := 0.3
const OFFSET := 0.35     # rungs stand this far in front of the climbing line
const HALF_WIDTH := 0.25
const OVERSHOOT := 0.3   # rails stick up one rung above the walkway to hold on to (1.0 looked far too long on wagons and roofs)
const GRAB_ABOVE := 1.0  # the invisible [E] box goes higher than the rails, so you can still aim at it from the top

var base := Vector3.ZERO
var top_y := 0.0
var face := Vector3.FORWARD
var exit := Vector3.ZERO

var _spot: Interactable
var _player: Node3D = null

static func make(parent: Node3D, base_pos: Vector3, top: float, face_dir: Vector3, exit_pos: Vector3, colour := "") -> Node3D:
	var l := Ladder.new()
	l.name = "Ladder"
	l.base = base_pos
	l.top_y = top
	l.face = Vector3(face_dir.x, 0.0, face_dir.z).normalized()
	l.exit = exit_pos
	parent.add_child(l)
	l.position = base_pos + l.face * OFFSET  # the node sits at base height (parent at the world origin, may not be in the tree yet)
	l.rotation.y = atan2(-l.face.x, -l.face.z)  # local -Z points at the wall
	l._build(colour if colour != "" else "STEEL_DARK")
	return l

func _build(colour: String) -> void:
	var h := top_y + OVERSHOOT - base.y
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx in [-HALF_WIDTH, HALF_WIDTH]:
		_add_box(st, Vector3(sx, h * 0.5, 0.0), Vector3(0.06, h, 0.06))
	var y := RUNG_GAP * 0.5
	while y < h:
		_add_box(st, Vector3(0.0, y, 0.0), Vector3(HALF_WIDTH * 2.0, 0.04, 0.04))
		y += RUNG_GAP
	var mi := MeshInstance3D.new()
	mi.name = "Rails"
	mi.mesh = st.commit()
	mi.material_override = Depot6Merge.material(colour)
	add_child(mi)

	_spot = Interactable.new()
	_spot.name = "ClimbSpot"
	_spot.prompt_text = "Wejdź po drabinie"
	_spot.max_distance = 2.0
	# Only 0.15 m out from the rungs: with your chest against the ladder your eyes must stay outside the box, or the aim ray misses it.
	var grab := top_y + GRAB_ABOVE - base.y
	_spot.add_box(Vector3(0.9, grab, 0.4), Vector3(0.0, grab * 0.5, -0.05))
	_spot.used.connect(_on_used)
	add_child(_spot)

func _add_box(st: SurfaceTool, at: Vector3, size: Vector3) -> void:
	var m := BoxMesh.new()
	m.size = size
	st.append_from(m, 0, Transform3D(Basis(), at))

func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		return
	_spot.enabled = not bool(_player.get("ladder_active"))
	# From the top (feet above the middle) you climb down, and may reach a bit further.
	var on_top := _player.global_position.y > (base.y + top_y) * 0.5
	_spot.prompt_text = "Zejdź po drabinie" if on_top else "Wejdź po drabinie"
	_spot.max_distance = 2.5 if on_top else 2.0

func _on_used() -> void:
	if _player != null and _player.has_method("start_climb"):
		_player.call("start_climb", self)
