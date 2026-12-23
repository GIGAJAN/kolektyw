# How the left hand moves while it uses something (#837): rows of [seconds, x, y, z, up, right, roll] from data/player.json
# HANDS.leftHand.use, run through smoothly. With "loopFrom" (seconds) the rows from there on go round and round until the use is over;
# without it the last row is held. Only what you see: how long a use takes is data/health.json.
extends RefCounted

## The pose [place, degrees up, right, rolled] at `t` seconds of `use`.
static func at(use: Dictionary, t: float) -> Array:
	var keys: Array = use["keys"]
	var last: float = keys[-1][0]
	var from: float = use.get("loopFrom", -1.0)
	var loops := from >= 0.0 and last > from
	if loops and t > last:
		t = from + fposmod(t - from, last - from)
	var i := 0
	while i < keys.size() - 2 and t >= float(keys[i + 1][0]):
		i += 1
	var a := pose(keys[i], 1)
	var b := pose(keys[i + 1], 1)
	var k := clampf(inverse_lerp(float(keys[i][0]), float(keys[i + 1][0]), t), 0.0, 1.0)
	return mix(a, b, smoothstep(0.0, 1.0, k) if not bool(use.get("round", false)) else k)

## A row of numbers as a pose, from its number `skip` on.
static func pose(row: Array, skip := 0) -> Array:
	return [Vector3(row[skip], row[skip + 1], row[skip + 2]), float(row[skip + 3]), float(row[skip + 4]), float(row[skip + 5])]

static func mix(a: Array, b: Array, k: float) -> Array:
	return [(a[0] as Vector3).lerp(b[0], k), lerpf(a[1], b[1], k), lerpf(a[2], b[2], k), lerpf(a[3], b[3], k)]
