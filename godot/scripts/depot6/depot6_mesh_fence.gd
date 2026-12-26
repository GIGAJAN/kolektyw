# Chain-link fence (#1125): areas.json FENCES entries with "kind": "mesh". Whole 2.5 m stretches of prop set "mesh_fence"
# (tools/bake_depot_props.py), so every side of the loop is a multiple of the span and a gate or a hole takes whole stretches.
# The points run clockwise seen on the map (north up): a stretch then turns its barbed wire outwards. You cannot walk or throw through it, but
# you see and are seen through it: its body is on layer WorldLayers.MESH. Sizes: shells.json "meshFence".
class_name Depot6MeshFence
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SET := "mesh_fence"

static func is_mesh(f: Dictionary) -> bool:
	return String(f.get("kind", "")) == "mesh"

# A piece's own +x along `along`.
static func _stand(zone: Depot6Zone, piece: String, at: Vector2, along: Vector2) -> void:
	Depot6Shapes.place(zone, SET, piece, {"o": at, "vv": Vector2(-along.y, along.x), "fy": 0.0})

# The gate's leaves: [hinge, direction of the leaf], both swung to the right of the line (inwards).
static func _leaves(c: Vector2, d: Vector2, half: float, cfg: Dictionary) -> Array:
	var deg: Array = cfg["leafDeg"]
	return [["leafa", c - d * half, d.rotated(deg_to_rad(-float(deg[0])))], ["leafb", c + d * half, (-d).rotated(deg_to_rad(float(deg[1])))]]

static func place(zone: Depot6Zone, f: Dictionary) -> void:
	var cfg: Dictionary = GameData.load_data("depot6/shells")["meshFence"]
	var span := float(cfg["span"])
	var kinds: int = cfg["kinds"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cfg["seed"])
	var last := -1
	for i in range(1, (f["pts"] as Array).size()):
		var a := Vector2(f["pts"][i - 1][0], f["pts"][i - 1][1])
		var b := Vector2(f["pts"][i][0], f["pts"][i][1])
		var d := (b - a).normalized()
		var gaps := Depot6Ground._gaps_for(f, f["pts"][i - 1], f["pts"][i])
		for k in roundi(a.distance_to(b) / span):
			var mid := (k + 0.5) * span
			var gap := {}
			for g: Dictionary in gaps:
				if mid > g["from"] and mid < g["to"]:
					gap = g["g"]
			if gap.is_empty():
				var kind := rng.randi_range(0, kinds - 1)
				if kind == last:  # never the same twice running
					kind = (kind + 1) % kinds
				last = kind
				_stand(zone, "span%d" % kind, a + d * span * k, d)
			elif gap.get("kind", "") == "hole":
				_stand(zone, "torn", a + d * span * k, d)
		for g: Dictionary in gaps:
			if g["g"].get("kind", "") == "hole":
				continue
			for t: float in [g["from"], g["to"]]:
				_stand(zone, "gatepost", a + d * t, d)
			for l: Array in _leaves(a + d * (g["from"] + g["to"]) * 0.5, d, (g["to"] - g["from"]) * 0.5, cfg):
				_stand(zone, l[0], l[1], l[2])

static func body(parent: Node3D, f: Dictionary) -> void:
	var cfg: Dictionary = GameData.load_data("depot6/shells")["meshFence"]
	var sb := StaticBody3D.new()
	sb.name = "MeshFence_" + String(f["id"])
	sb.collision_layer = WorldLayers.MESH
	sb.collision_mask = 0
	sb.set_meta("surface", "metal")
	parent.add_child(sb)
	for i in range(1, (f["pts"] as Array).size()):
		var a := Vector2(f["pts"][i - 1][0], f["pts"][i - 1][1])
		var b := Vector2(f["pts"][i][0], f["pts"][i][1])
		var d := (b - a).normalized()
		var gaps := Depot6Ground._gaps_for(f, f["pts"][i - 1], f["pts"][i])
		gaps.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p["from"] < q["from"])
		var from := 0.0
		for g: Dictionary in gaps:
			_wall(sb, a + d * from, a + d * float(g["from"]), cfg)
			from = g["to"]
			if g["g"].get("kind", "") != "hole":
				for l: Array in _leaves(a + d * (g["from"] + g["to"]) * 0.5, d, (g["to"] - g["from"]) * 0.5, cfg):
					_wall(sb, l[1], l[1] + (l[2] as Vector2) * float(cfg["leafW"]), cfg)
		_wall(sb, a + d * from, b, cfg)

static func _wall(sb: StaticBody3D, a: Vector2, b: Vector2, cfg: Dictionary) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(a.distance_to(b), cfg["colliderH"], cfg["colliderT"])
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3((a.x + b.x) * 0.5, float(cfg["colliderH"]) * 0.5, (a.y + b.y) * 0.5)
	cs.rotation.y = atan2(-(b.y - a.y), b.x - a.x)
	sb.add_child(cs)
