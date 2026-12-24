# Can you read the night? (#1083) Twelve fixed night views, each with the torch off and on: how much of the picture is black and how well the
# thing you must see there stands out. Needs a real window, the numbers come from the finished picture (after the retro pass):
#   python godot/tools/quiet.py --fixed-fps 60 --resolution 1280x720 -s res://tools/night_views.gd -- out=<absolute folder> [only=d6_yard,car_under] [readability=on] [ambient=0.5] [check]
# ambient = what if the whole place were lighter (only for these pictures). check = are the TARGETS met (the sample must be on)?
# Writes <view>_<off|on>.png, <view>_<off|on>_mask.png (magenta = the thing, green = what it is judged against) and numbers.json.
#   python godot/tools/night_table.py <before folder> <after folder>      prints the table before -> after
# The brightness of a pixel is its luma as the monitor gets it, in % of white (not linear light). BLACK: under 3 %. Contrast = the mean of
# the thing against the mean around it, both lifted to at least 3 %: two blacks have no contrast, whatever their ratio is.
# colour = the distance of the two mean colours in CIE Lab (about 2 is just visible side by side): brightness AND tint.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const PickupItem := preload("res://scripts/pickup_item.gd")
const BLACK := 3.0
const RING := 22        # picture pixels around the thing that count as its background
# eye, what you look at (off = the middle of the picture lies elsewhere), the thing: "item" nearest to at, "mesh" whose middle is nearest to
# at, "guard" put at at (his torch out: the hard case), "moon" = the lit floor round at, "strip" = floor boxes [middle, size] of the
# thing and of what lies beside it, "under" = the converter seen from under this car.
const VIEWS := {
	"d6_yard": {"place": "depot6", "eye": Vector3(10.0, 1.7, 52.0), "guard": Vector3(2.0, 0.0, 58.0)},
	"d6_hall_door": {"place": "depot6", "eye": Vector3(-35.2, 1.8, 49.0), "put": "circuit_board", "item": Vector3(-38.6, 0.1, 49.6)},
	"d6_hall_moon": {"place": "depot6", "eye": Vector3(-73.2, 1.8, 40.2), "moon": Vector3(-74.8, 0.1, 38.0), "look": Vector3(-72.0, 0.1, 37.4)},
	"d6_moon_in_beam": {"place": "depot6", "eye": Vector3(-73.2, 1.8, 40.2), "moon": Vector3(-74.4, 0.1, 38.2), "look": Vector3(-74.2, 0.1, 37.7), "in_beam": true},
	"d6_workshops": {"place": "depot6", "eye": Vector3(-75.0, 1.8, 80.5), "item": Vector3(-80.0, 0.1, 78.0)},
	"d6_corridor": {"place": "depot6", "eye": Vector3(-40.0, 1.8, 56.2), "put": "circuit_board", "item": Vector3(-45.0, 0.1, 56.3)},
	"d6_roof": {"place": "depot6", "eye": Vector3(-60.0, 14.2, 42.0), "mesh": Vector3(-60.0, 12.0, 45.56)},
	"car_rows": {"place": "carpark", "eye": Vector3(16.6, 1.7, -17.6), "mesh": Vector3(22.0, 0.7, -13.05)},
	"car_under": {"place": "carpark", "under": "lot_i"},
	"pgr_yard": {"place": "pgr", "eye": Vector3(28.0, 1.75, -45.5), "item": Vector3(24.0, 0.0, -44.0)},
	"pgr_cowshed": {"place": "pgr", "eye": Vector3(38.6, 1.85, -52.3), "item": Vector3(43.5, 0.15, -51.2)},
	"plots_path": {"place": "plots", "eye": Vector3(2.0, 1.7, 10.0), "look": Vector3(1.6, 0.2, 4.0),
		"strip": [Vector3(1.68, 0.03, 4.6), Vector3(0.9, 0.04, 2.6)], "beside": [Vector3(3.3, 0.05, 4.6), Vector3(0.9, 0.04, 2.6)]},
	"plots_anvil": {"place": "plots", "eye": Vector3(-2.4, 1.7, 13.9), "mesh": Vector3(-3.86, 0.45, 16.96)},
}

# What the sample promises, at least / at most.
const TARGETS := {
	"car_under_on": {"contrast": [2.5, INF], "black": [40.0, 80.0]},        # the converter reads, most of the picture stays black
	"d6_hall_moon_on": {"contrast": [2.5, INF], "tint": [3.0, 6.0]},        # the patch beside the torch is there, and cold
	"d6_corridor_on": {"feet": [5.0, 40.0], "black": [25.0, 60.0]},         # ground and walls beside the beam, still a dark corridor
}

var _place: Node3D
var _ambient := -1.0
var _player: Node3D

func _initialize() -> void:
	_run()

func _run() -> void:
	var out := ""
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
		elif a.begins_with("readability="):
			GameData.load_data("night")["readability"] = a.substr(12)
		elif a.begins_with("ambient="):
			_ambient = float(a.substr(8))
	DirAccess.make_dir_recursive_absolute(out)
	var numbers := {}
	for v: String in VIEWS:
		if not only.is_empty() and not only.has(v):
			continue
		for on: bool in [false, true]:
			if VIEWS[v].has("under") and not on:
				continue   # lying under a car the view brings its own torch
			var id := "%s_%s" % [v, "on" if on else "off"]
			numbers[id] = await measure(v, on, out + "/" + id)
			print("NIGHT %s %s" % [id, JSON.stringify(numbers[id])])
	var f := FileAccess.open(out + "/numbers.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(numbers, "\t"))
	f.close()
	var bad := 0
	if "check" in OS.get_cmdline_user_args():
		for id: String in TARGETS:
			for key: String in TARGETS[id]:
				var want: Array = TARGETS[id][key]
				if numbers.has(id) and (numbers[id][key] < want[0] or numbers[id][key] > want[1]):
					bad += 1
					print("FAIL: %s %s is %.2f, wanted %s" % [id, key, numbers[id][key], want])
		print("NIGHT VIEWS OK" if bad == 0 else "NIGHT VIEWS FAILED: %d" % bad)
	quit(0 if bad == 0 else 1)

# ---- the view ----

func _open(id: String) -> void:
	if _place != null:
		_place.free()
		_place = null
		await process_frame
	else:
		root.get_node("WorldClock").set_process(false)
		root.get_node("Places").set("autostart", false)
		root.get_node("Menu").queue_free()
	seed(1083)
	var state: Dictionary = root.get_node("GameState").state
	state["minutes"] = 23.0 * 60.0
	state["tools"] = ["hacksaw"]
	_place = (load("res://scenes/places/%s.tscn" % id) as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place
	_player = _place.get_node("Player")
	_player.set_process_input(false)
	_player.set_physics_process(false)
	await _frames(20)
	if _ambient >= 0.0:
		(_place.get_node("WorldEnvironment") as WorldEnvironment).environment.ambient_light_energy = _ambient
	for n in ["Guards", "RaidRun", "DustHaze"]:   # nothing that moves by itself
		if _place.has_node(n):
			_place.get_node(n).free()
	for n in _place.find_children("*", "Node", true, false):
		if n.has_method("_set_lit"):   # failing lamps: lit for good
			n.set_process(false)
			n.call("_set_lit", true)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

## The numbers of one view; with a path also its pictures.
func measure(v: String, torch: bool, path := "") -> Dictionary:
	var view: Dictionary = VIEWS[v]
	await _open(view["place"])
	var things: Array[MeshInstance3D] = []
	var beside: Array[MeshInstance3D] = []
	if view.has("under"):
		var car := _place.get_node("Cat_" + String(view["under"]))
		_look(car.to_global(Vector3(2.0, 1.7, 0.6)), car.to_global(Vector3(0, 0.6, 0.6)))
		await _frames(30)
		car.call("slide_in")
		for i in 240:
			if car.get("state") != "under":
				await process_frame
		things.append(_converter(car))
	else:
		var at: Vector3 = view.get("item", view.get("mesh", view.get("guard", view.get("moon", Vector3.ZERO))))
		if view.has("guard"):
			at += Vector3.UP * 1.0
			things = _guard(view["guard"], view["eye"])
		elif view.has("item"):
			things = _item(at, view.get("put", ""))
		elif view.has("mesh"):
			things = [_mesh_at(at)]
		elif view.has("moon"):
			for lit: bool in [true, false]:
				(things if lit else beside).append(_moon(at, lit, view))
		else:
			things.append(_slab(view["strip"][0], view["strip"][1]))
			beside.append(_slab(view["beside"][0], view["beside"][1]))
		(_player.get_node("Head/Camera3D/Flashlight") as Light3D).visible = torch
		(_player.get("_hands") as Node).call("set_torch", torch)
		_look(view["eye"], view.get("look", at))
	await _frames(50)
	for n in root.find_children("*", "CanvasLayer", true, false):
		if not n.is_in_group("retro_pass") and (n as CanvasLayer).layer > 0:
			(n as CanvasLayer).visible = false
	var marks := things.filter(func(m: MeshInstance3D) -> bool: return m.has_meta("mark")) + beside
	for m: MeshInstance3D in marks:
		m.visible = false
	paused = true
	await _frames(3)
	var img := root.get_texture().get_image()
	var cost := {"draws": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "lights": _lights()}
	for m in marks:
		m.visible = true
	var mask := await _mask(things, beside)
	paused = false
	if path != "":
		img.save_png(path + ".png")
		mask.save_png(path + "_mask.png")
	return read(img, mask, not beside.is_empty()).merged(cost)

func _look(eye: Vector3, at: Vector3) -> void:
	var d := at - eye
	_player.position = eye - Vector3.UP * 1.7
	_player.rotation.y = atan2(-d.x, -d.z)
	var head := _player.get_node("Head") as Node3D
	head.position.y = 1.7
	head.rotation = Vector3(atan2(d.y, Vector2(d.x, d.z).length()), 0, 0)
	for k in ["_prev_body", "_tick_body"]:
		_player.set(k, _player.position)
	for k in ["_prev_head", "_tick_head"]:
		_player.set(k, head.position)
	_player.reset_physics_interpolation()

# Lights whose reach touches the picture.
func _lights() -> int:
	var cam := root.get_camera_3d()
	var planes := cam.get_frustum()
	var n := 0
	for l: Light3D in root.find_children("*", "Light3D", true, false):
		if not l.is_visible_in_tree() or l.get_viewport() != root or l.light_energy <= 0.0:
			continue
		var reach: float = INF if l is DirectionalLight3D else (l.spot_range if l is SpotLight3D else l.omni_range)
		if planes.all(func(p: Plane) -> bool: return p.distance_to(l.global_position) < reach):
			n += 1
	return n

# ---- the things ----

func _guard(at: Vector3, eye: Vector3) -> Array[MeshInstance3D]:
	var g := GuardPatrol.create({"id": "T", "variant": "suchar", "speed": 1.0, "runSpeed": 3.0, "start": 0,
		"route": [{"x": at.x, "z": at.z, "pause_s": 1000.0, "look_yaw": 0}]}, GameData.load_data("depot6/guards")["tuning"], true)
	_place.add_child(g)
	g.drive_enabled = false
	g.set_physics_process(false)
	g.global_position = at
	g.rotation.y = atan2(at.x - eye.x, at.z - eye.z) + 1.2   # three quarters away from you
	for l in g.find_children("*", "Light3D", true, false):
		(l as Light3D).visible = false
	return _meshes(g)

func _meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if m.is_visible_in_tree():
			out.append(m)
	return out

func _item(at: Vector3, put: String) -> Array[MeshInstance3D]:
	if put != "":   # no loot lies here: this one is put down for the picture
		var p := PickupItem.new()
		p.item_id = put
		p.spot_id = "night_views"
		p.place_id = "night_views"
		_place.add_child(p)
		p.global_position = at
	var best: Node3D = null
	for n: Node3D in _place.find_children("*", "Node3D", true, false):
		if n.get_script() == PickupItem and (best == null or n.global_position.distance_to(at) < best.global_position.distance_to(at)):
			best = n
	return _meshes(best)

func _mesh_at(at: Vector3) -> MeshInstance3D:
	var best: MeshInstance3D = null
	var how := INF
	for m: MeshInstance3D in _place.find_children("*", "MeshInstance3D", true, false):
		var d := (m.global_transform * m.get_aabb()).get_center().distance_to(at)
		if d < how and m.is_visible_in_tree() and m.mesh != null and not _player.is_ancestor_of(m):
			how = d
			best = m
	return best

# Something invisible in the picture that only marks a place in the mask.
func _slab(at: Vector3, size: Vector3, turned := Basis.IDENTITY) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.set_meta("mark", true)
	m.visible = false
	_place.add_child(m)
	m.global_transform = Transform3D(turned, at)
	return m

# The converter alone: the part of the car's mesh that the cut takes away (catalytic_car.gd _show_cut).
func _converter(car: Node3D) -> MeshInstance3D:
	var whole: MeshInstance3D = car.get("_mesh")
	var half: Array = GameData.load_data("carpark/cut")["remove"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var f := whole.mesh.get_faces()
	var eye := root.get_camera_3d().global_position
	for i in range(0, f.size(), 3):
		var mid := whole.global_transform * ((f[i] + f[i + 1] + f[i + 2]) / 3.0)
		var d := (car.to_local(mid) - (car.get("_cat") as Vector3)).abs()
		if d.x <= half[0] and d.y <= half[1] and d.z <= half[2]:
			for k in 3:   # a hair nearer to the eye than the real one
				st.add_vertex((whole.global_transform * f[i + k]).lerp(eye, 0.004))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.set_meta("mark", true)
	m.visible = false
	_place.add_child(m)
	return m

# The moonlit floor around a point (lit), or the dark floor around that: squares of 10 cm that are wholly one or the other,
# all of them outside the torch's cone, or all well inside it ("in_beam").
func _moon(at: Vector3, lit: bool, view: Dictionary) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var reach := 14 if lit else 26
	var ahead: Vector3 = view["look"] - view["eye"]
	for i in range(-reach, reach + 1):
		for j in range(-reach, reach + 1):
			var q := at + Vector3(i, 0, j) * 0.1
			var off := rad_to_deg(ahead.angle_to(q - (view["eye"] as Vector3)))
			if (off > 20.0) if view.has("in_beam") else (off < 34.0):
				continue
			var own: Array = []
			var near := 0.0
			for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2.ZERO]:
				own.append(MoonPatches.at(q + Vector3(s.x, 0, s.y) * 0.04))
				near = maxf(near, MoonPatches.at(q + Vector3(s.x, 0, s.y) * 0.3))
			if own.min() < 0.5 if lit else (own.max() > 0.0 or near > 0.0):
				continue
			for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				st.add_vertex(q + Vector3(s.x * 0.05, 0.012, s.y * 0.05))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.set_meta("mark", true)
	m.visible = false
	_place.add_child(m)
	return m

# ---- the picture ----

# The same picture with the thing in magenta and its background in green, without fog and without the retro pass.
func _mask(things: Array, beside: Array) -> Image:
	for p in root.get_tree().get_nodes_in_group("retro_pass"):
		(p.get("_rect") as CanvasItem).visible = false
	for l in [[things, Color(1, 0, 1)], [beside, Color(0, 1, 0)]]:
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = l[1]
		paint.disable_fog = true
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		for m: MeshInstance3D in l[0]:
			m.material_overlay = null
			m.material_override = paint
			m.transparency = 0.0
			m.layers = 1
	await _frames(3)
	return root.get_texture().get_image()

## The picture and its mask -> the numbers.
static func read(img: Image, mask: Image, green: bool) -> Dictionary:
	img.convert(Image.FORMAT_RGB8)
	mask.convert(Image.FORMAT_RGB8)
	var w := img.get_width()
	var h := img.get_height()
	var a := img.get_data()
	var b := mask.get_data()
	var what := PackedByteArray()   # 1 the thing, 2 its background, 0 the rest
	what.resize(w * h)
	var box := Rect2i()
	for i in w * h:
		var r := b[i * 3]
		var g := b[i * 3 + 1]
		if r > 90 and b[i * 3 + 2] > 90 and g < 60:
			what[i] = 1
			var p := Rect2i(i % w, i / w, 1, 1)
			box = p if box.size.x == 0 else box.merge(p)
		elif green and g > 90 and r < 60 and b[i * 3 + 2] < 60:
			what[i] = 2
	if not green:   # nothing painted green: what lies within RING pixels of the thing
		for y in range(maxi(0, box.position.y - RING), mini(h, box.end.y + RING)):
			for x in range(maxi(0, box.position.x - RING), mini(w, box.end.x + RING)):
				if what[y * w + x] == 1:
					continue
				for s: Vector2i in [Vector2i(RING, 0), Vector2i(-RING, 0), Vector2i(0, RING), Vector2i(0, -RING), Vector2i(8, 8), Vector2i(-8, 8), Vector2i(8, -8), Vector2i(-8, -8), Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]:
					var q := Vector2i(x, y) + s
					if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and what[q.y * w + q.x] == 1:
						what[y * w + x] = 2
						break
	var low := 0   # black in the lowest third: the ground at your feet
	for i in range(w * (h * 2 / 3), w * h):
		if a[i * 3] * 0.2126 + a[i * 3 + 1] * 0.7152 + a[i * 3 + 2] * 0.0722 < BLACK * 2.55:
			low += 1
	var hist := PackedInt32Array()
	hist.resize(256)
	var sum := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var n := [0, 0, 0]
	for i in w * h:
		var c := Vector3(a[i * 3], a[i * 3 + 1], a[i * 3 + 2])
		hist[int(c.x * 0.2126 + c.y * 0.7152 + c.z * 0.0722)] += 1
		if what[i] > 0:
			sum[what[i]] += c
			n[what[i]] += 1
	var thing: Vector3 = sum[1] / maxf(1.0, n[1]) / 255.0
	var around: Vector3 = sum[2] / maxf(1.0, n[2]) / 255.0
	var dark := 0
	for i in int(BLACK * 2.55) + 1:
		dark += hist[i]
	var lt := luma(thing)
	var la := luma(around)
	var hi := maxf(maxf(lt, la), BLACK)
	var lo := maxf(minf(lt, la), BLACK)
	return {"black": 100.0 * dark / (w * h), "feet": 100.0 * low / (w * (h - h * 2 / 3)), "median": _part(hist, 0.5), "p95": _part(hist, 0.95), "thing": lt, "around": la,
		"contrast": hi / lo, "colour": lab(thing).distance_to(lab(around)), "thing_px": n[1], "around_px": n[2],
		"tint": (thing.z - thing.x) * 100.0, "tint_around": (around.z - around.x) * 100.0}

static func luma(c: Vector3) -> float:
	return (c.x * 0.2126 + c.y * 0.7152 + c.z * 0.0722) * 100.0

static func _part(hist: PackedInt32Array, share: float) -> float:
	var all := 0
	for k in hist:
		all += k
	var got := 0
	for i in 256:
		got += hist[i]
		if got >= all * share:
			return i / 2.55
	return 100.0

static func lab(c: Vector3) -> Vector3:
	var l := Color(c.x, c.y, c.z).srgb_to_linear()
	var f := func(t: float) -> float: return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0
	var x: float = f.call((l.r * 0.4124 + l.g * 0.3576 + l.b * 0.1805) / 0.9505)
	var y: float = f.call(l.r * 0.2126 + l.g * 0.7152 + l.b * 0.0722)
	var z: float = f.call((l.r * 0.0193 + l.g * 0.1192 + l.b * 0.9505) / 1.089)
	return Vector3(116.0 * y - 16.0, 500.0 * (x - y), 200.0 * (y - z))
