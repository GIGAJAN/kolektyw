# Headless test of the folding bicycle (#1160, scripts/folding_bike.gd): one mesh within its triangle budget, as big as the box you
# bump into, standing on the ground on both wheels and its kickstand, everything on the picture, the picture freshly baked.
#   godot --headless --path godot -s res://test/folding_bike_test.gd
# Prints "FOLDING BIKE OK" (exit 0) or "FOLDING BIKE FAIL: <reason>" (exit 1).
extends SceneTree

const Raid := preload("res://scripts/raid_vehicle.gd")
const Bike := preload("res://scripts/folding_bike.gd")
const Art := preload("res://scripts/folding_bike_art.gd")

const MAX_TRIANGLES := 1700

func _initialize() -> void:
	var why := _check()
	print("FOLDING BIKE OK" if why == "" else "FOLDING BIKE FAIL: " + why)
	quit(0 if why == "" else 1)

func _check() -> String:
	var bike := Raid.build("bike")
	var parts := bike.find_children("*", "MeshInstance3D", true, false)
	if bike.name != "Bike" or parts.size() != 1 or (parts[0] as MeshInstance3D).mesh.get_surface_count() != 1:
		return "not one mesh called Bike (%d parts)" % parts.size()
	var look := parts[0] as MeshInstance3D
	var v: PackedVector3Array = look.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = look.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	if v.size() / 3 > MAX_TRIANGLES:
		return "%d triangles, at most %d" % [v.size() / 3, MAX_TRIANGLES]
	var box := AABB(look.transform * v[0], Vector3.ZERO)
	var low := {"rear wheel": INF, "front wheel": INF, "kickstand": INF}
	for p: Vector3 in v:
		var q := look.transform * p
		box = box.expand(q)
		var part := "rear wheel" if q.x < -0.3 else "front wheel" if q.x > 0.3 else "kickstand" if q.z < -0.1 else ""
		if part != "":
			low[part] = minf(low[part], q.y)
	print("%d triangles, box %s from %s, lowest: %s" % [v.size() / 3, box.size, box.position, low])
	var want: Vector3 = Raid.size("bike")
	if absf(box.size.x - want.x) > 0.06 or absf(box.end.y - want.y) > 0.06 or box.size.z > want.z + 0.12:
		return "it is %s, the box you bump into is %s" % [box.size, want]
	for part: String in low:
		if absf(low[part]) > 0.015:
			return "the %s is %.3f m off the ground" % [part, low[part]]
	for q: Vector2 in uv:
		if not Rect2(0, 0, 1, 1).grow(0.0001).has_point(q):
			return "a part lies outside the picture: %s" % q
	bike.free()
	var fresh := Art.paint()
	var baked: Image = (load(Bike.PICTURE) as Texture2D).get_image()
	baked.convert(Image.FORMAT_RGBA8)
	if baked.get_size() != fresh.get_size() or not baked.has_mipmaps():
		return "the picture has another size or no mipmaps"
	var a := fresh.get_data()
	var b := baked.get_data()
	for i in a.size():
		if absi(a[i] - b[i]) > 2 and (i % 4 == 3 or a[i - i % 4 + 3] > 0):  # the import may recolour what is see-through
			return "the picture is not a fresh bake: run tools/bake_folding_bike.gd"
	return ""
