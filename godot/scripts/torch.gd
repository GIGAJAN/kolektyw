# The torch as its own object (scenes/torch.tscn): the model (fp_torch_mesh.gd, 25 cm long, barrel 3.2 cm) and a Grip marker.
# It never leaves the hand: fp_arms.gd parents it and lines the Grip marker up with the middle of the fist.
# The light it gives is the player's flashlight, so the object has no beam and no body of its own; only its glass glows.
# With the night readability sample on (#1083, data/night.json "spill") it also throws a little light beside the beam.
extends Node3D

const TorchMesh := preload("res://scripts/fp_torch_mesh.gd")

var _mesh := TorchMesh.new()
var _spill: OmniLight3D

func _ready() -> void:
	_mesh.name = "Mesh"
	add_child(_mesh)
	var grip := Marker3D.new()
	grip.name = "Grip"
	grip.position = Vector3(0.0, 0.0, TorchMesh.GRIP_Z)
	add_child(grip)

func grip_position() -> Vector3:
	return $Grip.position

func lens_position() -> Vector3:
	return to_global(Vector3(0.0, 0.0, TorchMesh.LENS_Z))

## The glass glows while the player's light is on.
func light(on: bool) -> void:
	_mesh.light(on)
	if _spill == null and on and Night.on():
		var cfg := Night.part("spill")
		_spill = Night.glow(cfg)
		_spill.name = "Spill"
		_spill.position = grip_position() + Vector3(cfg["at"][0], cfg["at"][1], cfg["at"][2])
		add_child(_spill)
	if _spill != null:
		_spill.visible = on

## Distances along the torch axis from the Grip marker toward the lens: [tail end, lens end] (tail is negative).
func extent_from_grip() -> Vector2:
	return Vector2(TorchMesh.GRIP_Z - float(TorchMesh.PROFILE[0][0]), TorchMesh.GRIP_Z - TorchMesh.LENS_Z)
