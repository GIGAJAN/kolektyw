# A look over the shoulder from the saddle (#1185): while a crouch key is held (crouching is off on the bike, so
# both are free), the head eases round to lookBackDeg on the side you last steered or looked to, tipped down a little:
# far enough to see the cart on the hook. Let go and it eases back to where the mouse had left it. The mouse is not
# read meanwhile; the bike goes on where it pointed. Numbers: data/bike.json. Used by ride_bike.gd.
extends RefCounted

const DONE := 0.0005        # the easing back is over when this little of the look is left (it would never quite end)

var share := 0.0            # 0 = looking where the mouse left the head, 1 = over the shoulder
var side := 1.0             # +1 = over the left shoulder (the default), -1 = the right
var held := false
var _want := 1.0            # the side last steered or looked to; taken as `side` once the head is back
var _prev := 0.0            # the share a tick ago, for the frames drawn between two ticks

# One tick. `steering`: A / D now, plus = left.
func tick(cfg: Dictionary, delta: float, steering: float) -> void:
	var now := Input.is_action_pressed("crouch_hold") or Input.is_action_pressed("crouch_toggle")
	# The side is chosen before the look, not swapped in the middle of it: while any of the look is left, a new side
	# would throw the view across from one shoulder to the other in one tick.
	# What is steered or looked to during the way back is kept, and counts for the next look.
	if not now and steering != 0.0:
		_want = signf(steering)
	if not now and share == 0.0:
		side = _want
	held = now
	_prev = share
	share = lerpf(share, 1.0 if held else 0.0, 1.0 - exp(-float(cfg["lookBackEase"]) * delta))
	if share < DONE and not held:
		share = 0.0

# The mouse turned the head by `radians` (plus = left) while not looking back. The side is kept until the head is back.
func turned(radians: float) -> void:
	if radians != 0.0 and not held:
		_want = signf(radians)

# Where the head really looks, `f` of the way from the last tick to this one (1 = now).
func yaw(head_yaw: float, cfg: Dictionary, f := 1.0) -> float:
	return lerpf(head_yaw, side * deg_to_rad(float(cfg["lookBackDeg"])), lerpf(_prev, share, f))

func pitch(head_pitch: float, cfg: Dictionary, f := 1.0) -> float:
	return lerpf(head_pitch, deg_to_rad(float(cfg["lookBackPitchDeg"])), lerpf(_prev, share, f))
