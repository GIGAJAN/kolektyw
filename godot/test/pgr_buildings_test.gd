# The farm's cowsheds and workshop (#856): you can walk through each of them end to end, round the fallen roof, into the feed room, down into the pit
# and out again; walls, troughs and the fallen roof stop you; stepping into the pit costs no health; the pictures keep to 512 px and 24 palette colours.
#   godot --headless --path godot --fixed-fps 60 -s res://test/pgr_buildings_test.gd        prints "PGR BUILDINGS OK"
extends SceneTree

const Pal := preload("res://scripts/palette.gd")
const FLOOR := 0.15
const MAX_TRIANGLES := {"cowshed_a": 60000, "cowshed_b": 45000, "workshop": 30000}

# Walks with the real player (keys, stairs, gravity) in plan metres [x, n]. Each point must be reached.
const WALKS := {
	"cowshed A, gable to gable down the passage": [[33.0, 51.4], [36.5, 51.4], [50.0, 52.0], [64.0, 52.2], [71.0, 51.6], [78.0, 52.0], [82.5, 52.3]],
	"cowshed A, in through the sample's gate, across, round behind the south stalls": [[59.9, 44.5], [59.9, 47.3], [60.6, 49.5], [60.6, 52.0], [78.9, 52.0], [78.9, 47.2], [62.0, 47.2]],
	"cowshed A, round the fallen roof": [[64.0, 52.0], [78.9, 52.0], [78.9, 56.9], [73.6, 56.9]],
	"cowshed A, north side from the west end to the fallen roof": [[36.4, 52.0], [36.4, 56.9], [48.0, 56.9], [64.0, 56.9]],
	"cowshed A, into the feed room": [[37.6, 52.0], [36.75, 51.6], [36.75, 50.0], [37.6, 48.6], [39.2, 48.4]],
	"cowshed B, gable to gable": [[33.0, 71.7], [36.5, 72.0], [57.0, 72.0], [70.0, 72.6], [82.5, 72.0]],
	"cowshed B, over the fallen wall's end by its gate": [[52.9, 64.0], [52.9, 67.4], [52.9, 72.0]],
	"workshop, through the big door to the back": [[11.8, 44.5], [11.9, 47.5], [11.3, 53.0], [11.3, 58.5], [13.0, 58.8], [14.0, 59.3]],
	"workshop, side door to the big door": [[19.4, 50.6], [16.6, 50.5], [14.6, 49.3], [12.6, 48.2], [11.9, 44.5]],
	"workshop, into the office": [[11.9, 47.5], [11.3, 58.5], [13.2, 59.6], [13.2, 62.6], [15.2, 62.6]],
	"the pit, down the steps, along it and back up": [[11.9, 47.5], [11.3, 53.0], [11.3, 58.6], [13.0, 58.6], [13.0, 56.0], [13.0, 50.6], [13.0, 56.0], [13.0, 58.8]],
}

# Straight sweeps that must be stopped: from, to.
const STOPS := {
	"cowshed A's front": [[45.0, 45.0], [45.0, 48.0]], "cowshed A's back": [[50.0, 59.0], [50.0, 56.0]], "its west gable": [[34.0, 48.5], [37.0, 48.5]], "its east gable": [[81.0, 56.0], [78.0, 56.0]],
	"a trough": [[50.0, 52.0], [50.0, 49.0]], "the fallen roof": [[63.0, 56.0], [73.5, 56.0]], "the feed room's wall": [[40.5, 48.6], [38.0, 48.6]],
	"cowshed B's front": [[45.0, 65.0], [45.0, 68.0]], "cowshed B's back": [[60.0, 79.0], [60.0, 76.0]],
	"the workshop's west wall": [[10.5, 58.4], [6.5, 58.4]], "its sliding door": [[15.0, 44.8], [15.0, 47.5]], "its north wall": [[11.8, 63.0], [11.8, 66.0]], "the workbench": [[10.5, 52.0], [8.0, 52.0]], "the axle": [[16.0, 50.4], [16.0, 55.0]], "the office glass": [[16.0, 59.6], [16.0, 62.0]],
}

var _bad := 0
var _place: Node3D
var _player: CharacterBody3D

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	_place = (load("res://scenes/places/pgr.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_place)
	_player = _place.get_node("Player")
	for i in 30:
		await physics_frame
	_looks()
	_pictures()
	_stops()
	for w: String in WALKS:
		await _walk(w, WALKS[w])
	print("PGR BUILDINGS OK" if _bad == 0 else "PGR BUILDINGS FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

func _looks() -> void:
	for id: String in MAX_TRIANGLES:
		var look := _place.get_node_or_null("Farm_" + id)
		if look == null:
			_check(false, "no look for " + id)
			continue
		var tris := 0
		for mi: MeshInstance3D in look.get_children():
			tris += mi.mesh.get_faces().size() / 3
			var mat := mi.material_override as StandardMaterial3D
			_check(mat != null and mat.albedo_texture != null, "one flat colour on %s of %s" % [mi.name, id])
		print("  %s: %d meshes, %d triangles" % [id, look.get_child_count(), tris])
		_check(tris > 8000 and tris < int(MAX_TRIANGLES[id]), "%s has %d triangles" % [id, tris])

func _pictures() -> void:
	var allowed := {}
	var consts := (Pal.new().get_script() as GDScript).get_script_constant_map()
	for k: String in consts:
		if consts[k] is Color:
			allowed[(consts[k] as Color).to_rgba32() >> 8] = true
	var count := 0
	for f in DirAccess.get_files_at("res://materials/pgr"):
		if not (f.begins_with("farm_") and f.ends_with(".png")):
			continue
		count += 1
		var im := (load("res://materials/pgr/" + f) as Texture2D).get_image()
		_check(im.get_width() <= 512 and im.get_height() <= 512, f + " is bigger than 512 px")
		_check(im.has_mipmaps(), f + " has no mipmaps: it would shimmer")
		var seen := {}
		var outside := 0
		for y in range(0, im.get_height(), 3):
			for x in range(0, im.get_width(), 3):
				var c := im.get_pixel(x, y)
				if c.a > 0.5:
					var key := c.to_rgba32() >> 8
					seen[key] = true
					outside += 0 if allowed.has(key) else 1
		_check(outside == 0, "%s: %d pixels outside the palette" % [f, outside])
		_check(seen.size() >= 8 and seen.size() <= 24, "%s: %d colours" % [f, seen.size()])
	_check(count >= 30, "only %d pictures" % count)

func _stops() -> void:
	for s: String in STOPS:
		var a: Array = STOPS[s][0]
		var b: Array = STOPS[s][1]
		var from := Vector3(a[0], FLOOR + 0.03, -float(a[1]))
		_check(_player.test_move(Transform3D(Basis.IDENTITY, from), Vector3(b[0], FLOOR + 0.03, -float(b[1])) - from), "walked through " + s)

# Turns the body to the next point and holds W, as a person would.
func _walk(title: String, points: Array) -> void:
	var a: Array = points[0]
	_player.global_position = Vector3(a[0], FLOOR + 0.1, -float(a[1]))
	_player.velocity = Vector3.ZERO
	var health: Object = _player.get("health")
	for i in 20:
		await physics_frame
	var before := float(health.call("hp", "legs"))
	var lowest := 9.0
	_key(true)
	for i in range(1, points.size()):
		var goal := Vector2(points[i][0], -float(points[i][1]))
		var near := 9.0
		var ticks := 0
		while ticks < 1200:
			var here := Vector2(_player.global_position.x, _player.global_position.z)
			near = here.distance_to(goal)
			if near < 0.22:
				break
			_player.rotation.y = atan2(-(goal.x - here.x), -(goal.y - here.y))
			lowest = minf(lowest, _player.global_position.y)
			await physics_frame
			ticks += 1
		if near >= 0.22:
			_check(false, "%s: stuck %.2f m before point %d %s, at (%.2f, %.2f, %.2f)" % [title, near, i, points[i], _player.global_position.x, _player.global_position.y, -_player.global_position.z])
			break
	_key(false)
	for i in 5:
		await physics_frame
	if title.contains("pit"):
		_check(lowest < -1.15 and lowest > -1.35, "the pit's floor is at %.2f" % lowest)
		_check(absf(_player.global_position.y - FLOOR) < 0.05, "did not come up out of the pit: y %.2f" % _player.global_position.y)
		var after := float(health.call("hp", "legs"))
		_check(before == after, "the pit hurt: %.0f -> %.0f" % [before, after])
	print("  walked: %s (lowest %.2f)" % [title, lowest])

func _key(down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_W
	ev.keycode = KEY_W
	ev.pressed = down
	Input.parse_input_event(ev)
