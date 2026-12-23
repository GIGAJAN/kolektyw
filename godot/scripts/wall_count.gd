# How many walls are between two points, the one rule of the guards' ears (guard_brain.gd) and the player's (muffle.gd,
# #980), so the two can never disagree: rays on physics layer 1, at most 2 walls count, each next ray starts 0.2 m past
# the last hit. A shut door is solid on layer 1, an open one is not. Who is not a wall is the caller's `exclude`.
extends RefCounted

const MAX_WALLS := 2

static func count(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array[RID], mask := 1) -> int:
	var origin := from
	var dir := (to - from).normalized()
	var n := 0
	for i in MAX_WALLS:
		var q := PhysicsRayQueryParameters3D.create(origin, to, mask)
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		n += 1
		origin = (hit["position"] as Vector3) + dir * 0.2
	return n
