# Headless test of the traction wires of depot 6 (#767):
#   godot --headless --path godot -s res://test/depot6_catenary_test.gd
# Checks: height of the contact wire over the rail, the wires follow their tracks, spans, every mast has a collider and stands clear of all
# tracks, wires have no collider, wire_segments() has as many pieces as the data asks for, the mesh budget.
# Prints "DEPOT6 CATENARY OK" (exit 0) or "DEPOT6 CATENARY FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const LOW := 5.75       # m over the rail, docs/TRACTION.md section 4: the floor and the ceiling of the real rules
const HIGH := 6.8
const OFF_TRACK := 1.1  # m sideways from the middle of the track (straight wire over a curve, plus the zigzag)
const MAX_SPAN := 70.0
const CLEAR := 2.1      # m from the middle of any track to the face of a mast (a wagon is 1.6 m)
const MAX_TRIS := 14000

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	var c := Depot6Catenary.cfg()
	var lay := Depot6Catenary.layout()
	var rail := Depot6Catenary.rail_top()
	var lowest := INF
	var highest := -INF
	var worst := 0.0
	var longest := 0.0
	var want := 0
	var by_id := {}
	for s: Dictionary in c["supports"]:
		by_id[s["id"]] = s
	for l: Dictionary in lay["lines"]:
		for i in (l["spans"] as Array).size():
			var a: Dictionary = l["points"][i]
			var b: Dictionary = l["points"][i + 1]
			var span := (a["contact"] as Vector3).distance_to(b["contact"])
			longest = maxf(longest, span)
			want += 2 * ceili(span / float(Depot6Catenary.sizes()["dropperEvery"]))
			var contact: PackedVector3Array = l["spans"][i]["contact"]
			var carrier: PackedVector3Array = l["spans"][i]["carrier"]
			for j in contact.size():
				var h := contact[j].y - rail
				lowest = minf(lowest, h)
				highest = maxf(highest, h)
				_check(carrier[j].y - contact[j].y > 0.3, "%s span %d: carrying cable only %.2f m over the wire" % [l["id"], i, carrier[j].y - contact[j].y])
				if not a["dead"] and not b["dead"]:
					worst = maxf(worst, absf(contact[j].z - Depot6Catenary.track_z(l["track"], contact[j].x)))
	_check(lowest >= LOW and highest <= HIGH, "contact wire %.2f..%.2f m over the rail" % [lowest, highest])
	_check(worst <= OFF_TRACK, "contact wire %.2f m off its track" % worst)
	_check(longest <= MAX_SPAN, "a span of %.1f m" % longest)
	var seg := Depot6Catenary.wire_segments()
	_check(seg.size() == want, "wire_segments: %d pieces, the data asks for %d" % [seg.size(), want])

	var scene := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await physics_frame
	await physics_frame
	var zone: Depot6Zone = scene.zones["catenary"]
	_check(zone.tris < MAX_TRIS, "%d triangles" % zone.tris)
	var space := root.get_world_3d().direct_space_state
	var masts := 0
	for s: Dictionary in c["supports"]:
		if s["kind"] in ["wall", "bridge"]:
			continue
		for z: float in ([float(s["z"]), float(s["z2"])] if s.has("z2") else [float(s["z"])]):
			masts += 1
			var q := PhysicsRayQueryParameters3D.create(Vector3(float(s["x"]), 1.5, z - 1.2), Vector3(float(s["x"]), 1.5, z))
			var hit := space.intersect_ray(q)
			_check(not hit.is_empty() and (hit["collider"] as Node).get_parent().name == "catenary", "%s at z %.1f has no collider" % [s["id"], z])
			for tr: Dictionary in GameData.load_data("depot6/tracks")["TRACKS"]:
				var tz := Depot6Catenary.track_z(tr["id"], float(s["x"]))
				_check(is_nan(tz) or absf(tz - z) - 0.26 >= CLEAR, "%s stands %.2f m from track %s" % [s["id"], absf(tz - z), tr["id"]])
	for sg in seg:  # a ray along every piece of wire must not hit anything of ours
		var q := PhysicsRayQueryParameters3D.create(sg["a"], sg["b"])
		var hit := space.intersect_ray(q)
		_check(hit.is_empty(), "wire of %s at %s runs into %s" % [sg["line"], sg["a"], hit.get("collider")])
	print("catenary: contact wire %.2f..%.2f m over the rail, at most %.2f m off its track, longest span %.1f m, %d pieces of wire, %d legs, %d meshes, %d triangles" % [lowest, highest, worst, longest, seg.size(), masts, zone.meshes, zone.tris])
	for f in _fails:
		print("DEPOT6 CATENARY FAIL: " + f)
	if _fails.is_empty():
		print("DEPOT6 CATENARY OK")
	quit(0 if _fails.is_empty() else 1)
