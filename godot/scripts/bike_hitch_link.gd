# The link of the bike's hitch while it is in use (#1184, built by bike_hitch_art.gd): a child of the cart's look, so
# its lashings stay on the handle, while its holed end (the eye) is kept on the bike's nail every frame. The nail stands on the line
# the cart turns about, so folding the drawbar moves nothing; what is left is small (the bike leaning, the bike's model
# gliding between two physics ticks) and is taken up by slanting the bar a little: the handle end does not move at all.
extends MeshInstance3D

const Art := preload("res://scripts/bike_hitch_art.gd")
const GameData := preload("res://scripts/game_data.gd")

var pin: Node3D             # "Pin" on the bike's bracket

func _ready() -> void:
	process_priority = 3   # after whoever places the bike and the cart this frame (ride_bike.gd, bike_remote.gd, bike_tow_remote.gd)
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_delta: float) -> void:
	pose()

func pose() -> void:
	var home := get_parent() as Node3D
	if not is_instance_valid(pin) or home == null:
		visible = false
		return
	var d := home.global_transform.affine_inverse() * pin.global_position - Art.EYE
	visible = d.length() < float(GameData.load_data("bike")["HITCH"]["maxSlantM"])   # further: no rubber band
	# every point moves by d times its share of the way from the handle to the eye
	var a := (Art.EYE - Art.GRIP) / (Art.EYE - Art.GRIP).length_squared()
	var b := Basis(Vector3.RIGHT + d * a.x, Vector3.UP + d * a.y, Vector3.BACK + d * a.z)
	transform = Transform3D(b, Art.GRIP - b * Art.GRIP)

# Where its two ends are now, in the world: [the eye, the lashed end].
func ends() -> Array:
	return [global_transform * Art.EYE, global_transform * Art.GRIP]
