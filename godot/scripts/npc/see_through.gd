# Windows a guard sees through although the collider is whole there (#1274): bodies, throws and sound are stopped as by the
# wall, only his eye passes. The place registers its panes (add); a place with none behaves as before. How little of an unlit man
# shows through them: data/stealth.json SEE_THROUGH.
class_name SeeThrough
extends RefCounted

const GROUP := &"see_through_glass"
const PANES := &"panes"
const SKIN := 0.005   # m: the two rays stop this short of the wall's faces, so they do not touch its collider

# panes: [{axis: "z" = the wall runs along z, its faces are x planes, "x" the other way; c: Vector2 of the two faces;
# hole: [along from, along to, y from, y to]}]. They leave with `parent`.
static func add(parent: Node, panes: Array) -> void:
	var holder := Node.new()
	holder.name = "SeeThroughGlass"
	holder.set_meta(PANES, panes)
	holder.add_to_group(GROUP)
	parent.add_child(holder)

## True when the line from `from` to `to` goes through one pane, through both faces of its wall inside the hole, and nothing
## solid stands before or behind it. Ask only when the straight line is blocked.
static func open(tree: SceneTree, space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array[RID]) -> bool:
	for holder in tree.get_nodes_in_group(GROUP):
		for pane: Dictionary in holder.get_meta(PANES):
			var cut := _cut(pane, from, to)
			if cut.x < cut.y:
				var margin := (to - from).normalized() * SKIN
				return _clear(space, from, from.lerp(to, cut.x) - margin, exclude) \
						and _clear(space, from.lerp(to, cut.y) + margin, to, exclude)
	return false

# The shares of the line (0..1) at which it goes into and out of the wall, if it does both inside the hole; else (1, 0).
static func _cut(pane: Dictionary, from: Vector3, to: Vector3) -> Vector2:
	var across := 0 if pane["axis"] == "z" else 2
	var along := 2 - across
	var d := to - from
	if absf(d[across]) < 0.0001:
		return Vector2(1.0, 0.0)
	var c: Vector2 = pane["c"]
	var t0 := (c.x - from[across]) / d[across]
	var t1 := (c.y - from[across]) / d[across]
	var cut := Vector2(minf(t0, t1), maxf(t0, t1))
	if cut.x <= 0.0 or cut.y >= 1.0:
		return Vector2(1.0, 0.0)
	var hole: Array = pane["hole"]
	for t: float in [cut.x, cut.y]:
		var at := from + d * t
		if at[along] < float(hole[0]) or at[along] > float(hole[1]) or at.y < float(hole[2]) or at.y > float(hole[3]):
			return Vector2(1.0, 0.0)
	return cut

static func _clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array[RID]) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, WorldLayers.SOLID)
	q.exclude = exclude
	return space.intersect_ray(q).is_empty()
