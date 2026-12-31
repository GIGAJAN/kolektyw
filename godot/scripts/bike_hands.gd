# Both hands on the bar while you ride the folding bike, and the torch strapped to the bar (#1181).
# The walking arms (fp_arms.gd) are drawn by their own camera with its own lens, so they cannot be lined up with a thing
# in the world. In the saddle they are hidden, and these arms stand in the WORLD instead: a child of the bike's model,
# drawn by the main camera, so they lean, turn and glide between ticks with the bike for free.
#   - The arms (bike_arms.gd) are the walking rig's own hand, forearm and jacket sleeve, the left one its mirror image. The
#     fists are closed round the grips, go with the bar and roll over it with the turn; each forearm points at a place that stays with the rider.
#   - "Front" copies the turn of the bike's bar (bike_front.gd) on every drawn frame: the torch stands on it, the arms follow it.
#   - The torch (scenes/torch.tscn, the very object you hold when walking) lies across the bar beside the stem, lens
#     forward; its strap of inner tube and wire is part of the bike add-ons' picture (bike_hitch_art.gd). The player's
#     own light is moved to its lens every frame, so it shines where the BAR points; stealth reads the same node as ever.
# Built in the bike's space: +X forward, y up, +Z the rider's right. ride_bike.gd calls put_on() and take_off().
# Test: test/bike_hands_test.gd.
extends Node3D

const Bike := preload("res://scripts/folding_bike.gd")
const HitchArt := preload("res://scripts/bike_hitch_art.gd")
const Arms := preload("res://scripts/bike_arms.gd")
const GameData := preload("res://scripts/game_data.gd")
const TORCH_SCENE := preload("res://scenes/torch.tscn")
const TorchMesh := preload("res://scripts/fp_torch_mesh.gd")

const ARMS_LAYER := 1 << 17                    # render layer 18, as well as the world's: only the fill light below looks for it
# Where the forearms point, how the hand closes, where the torch lies and the weak light on the arms: data/bike.json HANDS.

var _player: Node3D
var _light: SpotLight3D      # the player's own torch light, borrowed while riding
var _torch: Node3D
var _front: Node3D           # turns with the bar: the torch
var _arms: Arms
var _laid := Transform3D(Basis.IDENTITY, Vector3(INF, 0, 0))
var _lit := false

# ---- what ride_bike.gd calls ----

# Getting on: the walking arms go, these come. `bike_model` is the model that leans (ride_bike.gd `look`).
static func put_on(bike_model: Node3D, player: Node3D, cfg: Dictionary) -> Node3D:
	var hands: Node3D = (load("res://scripts/bike_hands.gd") as GDScript).new()
	hands.name = "BikeHands"
	hands.call("_build", player, cfg)
	bike_model.add_child(hands)
	return hands

# Getting off: the torch is back in the hand, the walking arms are back.
func take_off() -> void:
	if is_instance_valid(_light):
		_light.rotation = Vector3.ZERO   # player.gd and fp_arms.gd place it from the next frame on
	if is_instance_valid(_player) and _player.has_method("show_arms"):
		_player.call("show_arms", true)
	HitchArt.strap(get_parent() as Node3D, false)
	get_parent().remove_child(self)
	queue_free()

func _build(player: Node3D, cfg: Dictionary) -> void:
	_player = player
	if player.has_method("show_arms"):
		player.call("show_arms", false)
	var eye := Vector3(-float(cfg["seatBackM"]), float(cfg["eyeHeight"]), 0.0)
	var own: Dictionary = data()
	_front = Node3D.new()
	_front.name = "Front"
	add_child(_front)
	_arms = Arms.new()
	_arms.name = "Arms"
	_arms.build(eye, own, ARMS_LAYER)
	add_child(_arms)
	_torch = TORCH_SCENE.instantiate() as Node3D
	_torch.name = "BarTorch"
	_torch.transform = torch_frame()
	_front.add_child(_torch)
	# The night is dark and the torch looks away from you: without this the arms are two black shapes. It touches the
	# arms and the torch only, never the world.
	var fill := OmniLight3D.new()
	fill.name = "Fill"
	fill.light_color = Palette.TORCH_BULB
	fill.light_energy = float(own["fillEnergy"])
	fill.omni_range = float(own["fillRangeM"])
	fill.light_specular = 0.0
	fill.light_cull_mask = ARMS_LAYER
	fill.position = _v3(own["fillAt"])
	add_child(fill)
	_light = player.get_node_or_null("Head/Camera3D/Flashlight") as SpotLight3D
	process_priority = 10   # after player.gd and fp_arms.gd have put the light where a hand would hold it, and after the bar has turned

func _ready() -> void:
	for part: MeshInstance3D in _torch.find_children("*", "MeshInstance3D", true, false):
		part.layers |= ARMS_LAYER
	HitchArt.strap(get_parent() as Node3D, true)
	_lit = not _light.visible if is_instance_valid(_light) else false
	follow()

func _process(_delta: float) -> void:
	follow()

# The torch goes where the bar is now, the arms after it, the light into the torch's glass.
func follow() -> void:
	var bar := get_parent().get_node_or_null("Look/Front") as Node3D if get_parent() != null else null
	_front.transform = bar.transform if bar != null else Transform3D.IDENTITY
	if not _front.transform.is_equal_approx(_laid):
		_laid = _front.transform
		_arms.pose(_laid)
	_aim()

# The player's light sits in the strapped torch's glass and looks where the torch looks.
func _aim() -> void:
	if not is_instance_valid(_light) or not is_inside_tree():
		return
	var lens := _front.global_transform * torch_frame() * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, TorchMesh.LENS_Z))
	_light.global_transform = lens.orthonormalized()
	if _lit != _light.visible:
		_lit = _light.visible
		_torch.call("light", _lit)

# Where the strapped torch lies on the bar (in the front's space, the bar not turned): its lens (-z) forward and a little down.
static func torch_frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3.RIGHT, -deg_to_rad(float(data()["torchDipDeg"]))), _v3(data()["torchAt"]))

static func data() -> Dictionary:
	return GameData.load_data("bike")["HANDS"]

static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func triangles() -> Dictionary:
	var torch := 0
	for m: ArrayMesh in [TorchMesh.body(), TorchMesh.lens()]:
		var a := m.surface_get_arrays(0)
		torch += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	var arms := (Arms.mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return {"arms": arms, "torch": torch, "strap": HitchArt.triangles()["strap"]}
