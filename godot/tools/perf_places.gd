# Performance table of every place (#843): loads each place of data/perf_views.json, looks from its viewpoints and
# prints one table, the three heaviest viewpoints and a CSV. Measures only, changes nothing in the game.
#   python godot/tools/quiet.py -s res://tools/perf_places.gd              (real numbers: a window nobody sees)
#   godot --headless --path godot -s res://tools/perf_places.gd            (meshes, lights, load time only)
#   options after "--": --quick (2 + 3 frames, for the test), --csv=<path>
# It never touches the player's save: user:// is moved to a throwaway folder before anything can read or write it.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

var _cfg: Dictionary
var _real := false
var _software := false
var _warmup := 30
var _frames := 120
var _csv := ""
var _save := ""      # the player's real save.json, only ever read (to prove it did not change)
var _save_hash := ""
var _tmp := ""
var _rows: Array[Dictionary] = []
var _failed := false
var _flip := 1.0

func _initialize() -> void:
	_save = OS.get_user_data_dir().path_join("save.json")
	_save_hash = _hash(_save)
	_csv = OS.get_user_data_dir().path_join("logs/perf_places.csv")
	if not _isolate():
		printerr("PERF PLACES: could not move user:// away from the player's save, nothing was run")
		quit(1)
		return
	_cfg = GameData.load_data("perf_views")
	_warmup = int(_cfg["warmup_frames"])
	_frames = int(_cfg["frames"])
	for arg in OS.get_cmdline_user_args():
		if arg == "--quick":
			_warmup = 2
			_frames = 3
		elif arg.begins_with("--csv="):
			_csv = arg.substr(6)
	# No saved place and no title screen behind the measured one.
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	# The same world every run: fixed random seeds, a new game, and a frozen clock (guards and lamps stand still),
	# so two runs count exactly the same things.
	Engine.time_scale = 0.0
	physics_interpolation = false  # with no game time passing, interpolation would draw moved things at their old spot
	_reseed()
	var gs := root.get_node("GameState")
	gs.reset_state()
	gs.state["worldSeed"] = int(_cfg["seed"])
	_real = DisplayServer.get_name() != "headless"
	if _real:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		DisplayServer.window_set_size(Vector2i(1280, 720))
		var adapter := RenderingServer.get_video_adapter_name().to_lower()
		_software = adapter.contains("llvmpipe") or adapter.contains("swiftshader") or adapter.contains("softpipe")
	Engine.max_fps = 0
	# Whether a depot guard has his dog is rolled anew each raid (9 meshes, about 20 draw calls): same dice every run.
	load("res://scripts/depot6/depot6_guards.gd").set("dog_seed", int(_cfg["seed"]))
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # the men at the same spots, comparable numbers
	_run()

func _reseed() -> void:
	seed(int(_cfg["seed"]))

# user:// is read from the project settings every time it is used, so this redirects every later read and write.
func _isolate() -> bool:
	var real_dir := OS.get_user_data_dir()
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", "zlomiarz_perf_%d" % OS.get_process_id())
	_tmp = OS.get_user_data_dir()
	if _tmp == real_dir or not _tmp.get_file().begins_with("zlomiarz_perf_"):
		return false
	DirAccess.make_dir_recursive_absolute(_tmp)
	# The renderer made its shader cache folders at start-up: without the same ones here it prints an error per shader.
	_mirror_dirs(real_dir.path_join("shader_cache"), _tmp.path_join("shader_cache"))
	return true

func _mirror_dirs(from: String, to: String) -> void:
	for d in DirAccess.get_directories_at(from):
		DirAccess.make_dir_recursive_absolute(to.path_join(d))
		_mirror_dirs(from.path_join(d), to.path_join(d))

func _run() -> void:
	await process_frame
	for place in _cfg["places"]:
		await _measure(place)
	_report()
	_remove_dir(_tmp)
	quit(1 if _failed else 0)

func _measure(place: Dictionary) -> void:
	_reseed()
	# "elevator", "minutes": the saved state the place is measured in (#1001)
	var gs := root.get_node("GameState")
	gs.reset_state()
	gs.state["worldSeed"] = int(_cfg["seed"])
	if place.has("elevator"):
		gs.state["elevator"]["stage"] = int(place["elevator"])
	if place.has("minutes"):
		gs.state["minutes"] = float(place["minutes"])
		root.get_node("WorldClock").set_process(false)
	var t0 := Time.get_ticks_usec()
	var packed := load(place["scene"]) as PackedScene
	if packed == null:
		printerr("PERF PLACES: cannot load %s" % place["scene"])
		_failed = true
		return
	var scene := packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	await process_frame
	var load_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var player := scene.get_node_or_null("Player") as Node3D
	if player != null:
		player.set_process_input(false)  # the real mouse must not turn anything
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.far = 1000.0
	root.add_child(cam)
	for view in place["views"]:
		var pos := Vector3(view["x"], view["y"], view["z"])
		var yaw := deg_to_rad(float(view["yaw"]))
		cam.global_position = pos
		cam.rotation = Vector3(0, yaw, 0)
		cam.make_current()
		if player != null:  # the player stands there too: distance switches and the torch follow him
			player.global_position = Vector3(pos.x, pos.y - 1.58, pos.z)
			player.rotation.y = yaw
		if scene.has_method("update_cells"):
			scene.call("update_cells")
		for i in _warmup:
			await process_frame
		var row := {"place": place["name"], "view": view["name"], "load_ms": load_ms}
		var times: Array[float] = []
		var last := Time.get_ticks_usec()
		for i in _frames:
			if place.get("redraw_shadows", false):
				_nudge_lamps()
			await process_frame
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
		if _real:
			if place.get("redraw_shadows", false):
				_nudge_lamps()
			await RenderingServer.frame_post_draw
			row["draw_calls"] = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			row["triangles"] = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			times.sort()
			var sum := 0.0
			for t in times:
				sum += t
			row["avg_ms"] = sum / times.size()
			row["p95_ms"] = times[ceili(times.size() * 0.95) - 1]
		var planes := cam.get_frustum()
		row["meshes"] = _count_meshes(cam, planes)
		var lights := _count_lights(cam, planes)
		row["lights"] = lights[0]
		row["shadow_lights"] = lights[1]
		_rows.append(row)
	cam.queue_free()
	current_scene = null
	scene.queue_free()
	await process_frame
	await process_frame

# A still lamp keeps the shadow it has drawn; moved by a hair it draws it again. That is the worst frame, the one you get
# while things change (#1001).
func _nudge_lamps() -> void:
	_flip = -_flip
	for l: Node3D in root.find_children("*", "OmniLight3D", true, false) + root.find_children("*", "SpotLight3D", true, false):
		l.position.x += 0.0002 * _flip

# Meshes that are shown, inside their distance range and inside the camera frustum (as depot6_perf.gd does).
func _count_meshes(cam: Camera3D, planes: Array[Plane]) -> int:
	var count := 0
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var end := mi.visibility_range_end
		if end > 0.0 and cam.global_position.distance_to(mi.global_position) > end:
			continue
		if not _outside(mi.global_transform * mi.get_aabb(), planes):
			count += 1
	return count

# [lights whose reach touches the view, how many of them cast shadows]
func _count_lights(cam: Camera3D, planes: Array[Plane]) -> Array[int]:
	var out: Array[int] = [0, 0]
	for n in root.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if not l.is_visible_in_tree() or l.light_energy <= 0.0:
			continue
		if not (l is DirectionalLight3D):
			if l.distance_fade_enabled and cam.global_position.distance_to(l.global_position) > l.distance_fade_begin + l.distance_fade_length:
				continue
			if _outside(l.global_transform * l.get_aabb(), planes):
				continue
		out[0] += 1
		if l.shadow_enabled:
			out[1] += 1
	return out

# Frustum planes point OUT: the box is outside when its most "inside" corner is over one of them.
func _outside(box: AABB, planes: Array[Plane]) -> bool:
	for p in planes:
		if p.distance_to(box.get_support(-p.normal)) > 0.0:
			return true
	return false

const COLUMNS := [["place", "miejsce", "%-10s"], ["view", "punkt", "%-24s"], ["draw_calls", "rysowania", "%9s"],
	["triangles", "trojkaty", "%9s"], ["meshes", "meshe", "%5s"], ["lights", "swiatla", "%7s"],
	["shadow_lights", "z cieniem", "%9s"], ["avg_ms", "sr. ms", "%8s"], ["p95_ms", "p95 ms", "%8s"], ["load_ms", "ladowanie ms", "%12s"]]

func _cell(row: Dictionary, key: String) -> String:
	if not row.has(key):
		return "-"
	if key.ends_with("_ms"):
		return "%.0f" % row[key] if key == "load_ms" else "%.1f" % row[key]
	return str(row[key])

func _report() -> void:
	var mode := "HEADLESS (bez renderera: rysowania, trojkaty i czasy klatek = '-')"
	if _real:
		mode = "OKNO %dx%d, %s, %s" % [root.size.x, root.size.y, str(ProjectSettings.get_setting("rendering/renderer/rendering_method")), RenderingServer.get_video_adapter_name()]
		if _software:
			mode += "\nRENDERER PROGRAMOWY (bez karty graficznej): czasy klatek sluza tylko do porownania miejsc miedzy soba"
	print("")
	print("PERF PLACES: tryb %s" % mode)
	print("Klatki: %d rozgrzewki + %d mierzonych na punkt, vsync wylaczony, czas gry zatrzymany, seed %d. Rysowania i trojkaty razem z cieniami." % [_warmup, _frames, int(_cfg["seed"])])
	print("Ladowanie = cale miejsce (to samo dla kazdego jego punktu).")
	var head: Array[String] = []
	for c in COLUMNS:
		head.append(c[2] % c[1])
	print(" | ".join(head))
	var csv: Array[String] = [",".join(COLUMNS.map(func(c: Array) -> String: return c[0]))]
	for row in _rows:
		var line: Array[String] = []
		var fields: Array[String] = []
		for c in COLUMNS:
			var text := _cell(row, c[0])
			line.append(c[2] % text)
			fields.append('"%s"' % text if text.contains(",") else text)
		print(" | ".join(line))
		csv.append(",".join(fields))
	_report_heaviest()
	DirAccess.make_dir_recursive_absolute(_csv.get_base_dir())
	var file := FileAccess.open(_csv, FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(csv) + "\n")
		file.close()
		print("CSV: %s" % _csv)
	else:
		print("CSV: nie udalo sie zapisac %s" % _csv)
		_failed = true
	var after := _hash(_save)
	print("Zapis gry %s: przed %s, po %s" % [_save, _save_hash, after])
	if after != _save_hash:
		_failed = true

func _report_heaviest() -> void:
	var key := "draw_calls" if _real else "meshes"
	var second := "triangles" if _real else "lights"
	var sorted := _rows.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a[second] > b[second] if a[key] == b[key] else a[key] > b[key])
	print("3 najciezsze punkty (wg: %s):" % ("polecen rysowania" if _real else "liczby meshy"))
	for i in mini(3, sorted.size()):
		var r: Dictionary = sorted[i]
		print("  %d. %s, %s: %d" % [i + 1, r["place"], r["view"], r[key]])
	var limits: Dictionary = _cfg["limits"]
	print("Ponad limit (%d polecen, %d trojkatow, %d ms ladowania, %.1f ms klatki):" % [int(limits["draw_calls"]), int(limits["triangles"]), int(limits["load_ms"]), float(limits["frame_ms"])])
	var checks := [["draw_calls", "draw_calls"], ["triangles", "triangles"], ["load_ms", "load_ms"]]
	if not _software:  # a software renderer's frame times say nothing about a real graphics card
		checks.append(["p95_ms", "frame_ms"])
	var any := false
	for r in _rows:
		var over: Array[String] = []
		for c in checks:
			if r.has(c[0]) and float(r[c[0]]) > float(limits[c[1]]):
				over.append("%s %s" % [c[0], _cell(r, c[0])])
		if not over.is_empty():
			any = true
			print("  %s, %s: %s" % [r["place"], r["view"], ", ".join(over)])
	if not any:
		print("  nic")

func _hash(path: String) -> String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "(brak pliku)"

func _remove_dir(path: String) -> void:
	for d in DirAccess.get_directories_at(path):
		_remove_dir(path.path_join(d))
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)
