# The bar's own front door (#1123) on the common hinge (scripts/swing_door.gd, numbers data/doors.json): only the look is its own.
# look = the leaf baked where it stands when shut (Look/OutLeaf); its frame is part of the house. It opens inwards only, away from the light under the canopy.
extends SwingDoor

var look: MeshInstance3D

func _leaf_mesh(_w: float, _h: float, _t: float, _mat: Material) -> ArrayMesh:
	return look.mesh as ArrayMesh

func _frame_mesh(_fw: float, _d: float, _mat: Material) -> ArrayMesh:
	return ArrayMesh.new()

## The bar's look on the hinge: no frame of its own, the baked leaf. `bar` = where the bar stands, seen from the door's parent
## (the mesh is drawn in the bar's axes, where the door stands shut in it). Depot 6 uses only this and free_sides.
func dress(bar := Transform3D.IDENTITY) -> void:
	free_sides = {1: true, -1: false}
	get_node("Frame").free()
	var leaf := get_node("Pivot/Leaf") as MeshInstance3D
	leaf.material_override = look.material_override
	leaf.layers = look.layers
	leaf.transform = (transform * Transform3D(Basis.IDENTITY, _pivot.position)).affine_inverse() * bar
	look.free()

## In the sample: the door's own handling on top of the look.
func hang() -> void:
	dress()
	occupied_fn = _somebody
	asked.connect(func(_d: SwingDoor) -> void: use(get_tree().get_first_node_in_group("player") as Node3D))

## The player pushes it: open, or shut unless he stands in the doorway.
func use(player: Node3D) -> void:
	if player == null or (is_open() and in_doorway(player.global_position)):
		return
	var quiet := player.has_method("stealth_state") and bool((player.call("stealth_state") as Dictionary).get("crouched", false))
	if player.has_method("hand_door_push"):
		player.call("hand_door_push")
	set_want(0 if is_open() else side_away_from(player.global_position), quiet)

func _somebody() -> bool:
	return get_tree().get_nodes_in_group("player").any(func(n: Node) -> bool: return in_doorway((n as Node3D).global_position))
