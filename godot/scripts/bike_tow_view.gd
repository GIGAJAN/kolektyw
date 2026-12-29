# How the towed cart is DRAWN between two physics ticks (#1185). The cart's body is moved on ticks only (bike_tow.gd);
# the rider's view and the bike's model are blended between ticks (player.gd, ride_bike.gd), so a cart drawn where its
# body is would jump back and forth against them on a screen faster than the 60 ticks a second: 78 mm a frame at 144.
# So its look and its load are drawn at lerp(the pose a tick ago, the pose now, how far into the tick this frame is).
# The body and its collider are never touched. Steps of the cart onto a low thing and off it are eased the same way
# as the view (bike.json eyeEase). The bar to the bike (bike_hitch_link.gd) hangs under the look and reaches for the
# bike's pin each frame after this, so it ends on the blended handle and the blended pin.
extends RefCounted

var cart: CharacterBody3D
var drop := 0.0             # metres the cart is still drawn below (or above) a step it has made
var most := 0.3             # ... at most (bike.json BIKE.ground.viewDropMaxM)
var _prev_at := Vector3.ZERO
var _prev_yaw := 0.0
var _prev_drop := 0.0
var _now_at := Vector3.ZERO
var _now_yaw := 0.0
var _now_drop := 0.0

func start(the_cart: CharacterBody3D, drop_most: float) -> void:
	cart = the_cart
	most = drop_most
	still()

# One tick has been made: the cart rolled from where it was to where it is. `stepped`: metres up it went by a step.
func rolled(stepped: float, ease: float, delta: float) -> void:
	_prev_at = _now_at
	_prev_yaw = _now_yaw
	_prev_drop = _now_drop
	drop = clampf(drop + stepped, -most, most)
	drop = lerpf(drop, 0.0, 1.0 - exp(-ease * delta))
	_now_at = cart.global_position
	_now_yaw = cart.rotation.y
	_now_drop = drop

# Nothing moved this tick (taken back, or put somewhere by hand): drawn where it is.
func still() -> void:
	_now_at = cart.global_position
	_now_yaw = cart.rotation.y
	_now_drop = drop
	_prev_at = _now_at
	_prev_yaw = _now_yaw
	_prev_drop = _now_drop

# A drawn frame, `f` of the way from the last tick to the next.
func show(f: float) -> void:
	if cart.global_position != _now_at:
		still()   # moved by someone else since my tick
	var now := Transform3D(Basis(Vector3.UP, _now_yaw), _now_at)
	var seen := Transform3D(Basis(Vector3.UP, lerp_angle(_prev_yaw, _now_yaw, f)), _prev_at.lerp(_now_at, f) + Vector3.DOWN * lerpf(_prev_drop, _now_drop, f))
	_put(now.affine_inverse() * seen)

# Off the hook, or nobody rides: drawn exactly where the body is.
func clear() -> void:
	drop = 0.0
	if is_instance_valid(cart):
		still()
		_put(Transform3D.IDENTITY)

func _put(offset: Transform3D) -> void:
	for part: String in ["_look", "_load_view"]:
		var node := cart.get(part) as Node3D
		if node != null:
			node.transform = offset
