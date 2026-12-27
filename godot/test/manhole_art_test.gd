# The manhole's looks (#1128): baked pictures equal a fresh bake, sizes are the decided ones, nothing to trip over and no colliders, and the lid
# can lie on the floor as a dropped thing.
#   godot --headless --path godot -s res://test/manhole_art_test.gd
# Prints "MANHOLE ART OK" (exit 0) or "MANHOLE ART FAIL: <reason>" (exit 1).
extends SceneTree

const Art := preload("res://scripts/manhole_art.gd")
const Paint := preload("res://scripts/manhole_paint.gd")
const PickupScript := preload("res://scripts/pickup_item.gd")

var _bad := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_bad += 1
		print("MANHOLE ART FAIL: ", why)

func _run() -> void:
	for n: String in Paint.NAMES:
		var baked := Image.load_from_file(ProjectSettings.globalize_path(Paint.DIR + n + ".png"))
		baked.convert(Image.FORMAT_RGBA8)
		_check(baked.get_data() == Paint.paint(n).get_data(), "%s.png is not a fresh bake: run tools/bake_manhole.gd" % n)
	var lid := Art.lid_mesh().get_aabb()
	var ring := Art.ring_mesh().get_aabb()
	_check(absf(lid.size.x - 0.62) < 0.01 and absf(lid.size.y - 0.04) < 0.001 and absf(lid.position.y) < 0.001, "the lid measures %s" % lid)
	_check(ring.size.x > 0.88 and ring.size.x < 0.98 and ring.end.y <= 0.02, "the ring measures %s" % ring)
	_check(absf(Art.lid_closed_y() + lid.end.y - ring.end.y) < 0.001, "the shut lid is not level with its frame")
	var hole := Art.hole()
	_check(hole.position.y > 0.0 and hole.position.y < ring.end.y, "the hole lies at %.3f" % hole.position.y)
	for m: MeshInstance3D in [Art.ring(), Art.lid(), hole]:
		_check(m.get_child_count() == 0, "%s brings something with it" % m.name)
		print("  %s: %d triangles" % [m.name, m.mesh.get_faces().size() / 3])
		m.free()
	# As wide as the sack: with one, two or more of them (a car's load) every thing must still find a place in the pile
	var cfg: Dictionary = preload("res://scripts/game_data.gd").load_data("bag_view")["BAG_VIEW"]
	for bag: Array in [["manhole_lid"], ["manhole_lid", "medal", "extension_cord"], ["manhole_lid", "manhole_lid", "scrap_beam"], ["manhole_lid", "manhole_lid", "manhole_lid", "manhole_lid"]]:
		for f: float in [0.0, 0.5, 1.0]:
			for t: Dictionary in preload("res://scripts/bag_sack_pile.gd").lay(bag, f, cfg)["things"]:
				_check(t.has("xform"), "%s has no place in the bag %s at %.1f" % [t["id"], bag, f])
	var thing := PickupScript.new()
	thing.item_id = "manhole_lid"
	root.add_child(thing)
	var shown := false
	for c in thing.get_children():
		shown = shown or (c is MeshInstance3D and (c as MeshInstance3D).mesh == Art.lid_mesh())
	_check(shown, "a dropped lid is not the lid")
	thing.free()
	if _bad == 0:
		print("MANHOLE ART OK")
	quit(1 if _bad else 0)
