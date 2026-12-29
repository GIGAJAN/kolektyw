# One thing that turns on an axle: a wheel of the bike or the cart, or the bike's cranks (#1178). It is told on every
# physics tick how far its own point of the ground went (metres, minus = backwards) and turns by that over its
# radius; between two ticks the drawn angle is blended like everything else that moves, or it would judder above
# 60 Hz. Standing still it keeps the angle it stopped at. Used by bike_front.gd and cart_wheels.gd.
extends RefCounted

# A guard, not a tunable: more than this in one tick (36 m/s) is no rolling, the thing was put somewhere else.
const MAX_STEP_M := 0.6

var radius := 0.25
var angle := 0.0            # radians rolled so far, plus = forwards
var _prev := 0.0

func _init(radius_m: float) -> void:
	radius = radius_m

# One tick: the ground under it went by `metres`.
func roll(metres: float) -> void:
	_prev = angle
	if absf(metres) <= MAX_STEP_M:
		angle += metres / radius
	if absf(angle) > 1000.0:   # keep the numbers small; a whole number of turns changes nothing you see
		var turns := floorf(angle / TAU) * TAU
		angle -= turns
		_prev -= turns

# The angle to draw, `f` of the way from the last tick to this one.
func at(f: float) -> float:
	return lerpf(_prev, angle, clampf(f, 0.0, 1.0))

# A part built in its owner's space, turned by `turned` radians about the line through `centre` along `axis`.
static func about(centre: Vector3, axis: Vector3, turned: float) -> Transform3D:
	var b := Basis(axis, turned)
	return Transform3D(b, centre - b * centre)
