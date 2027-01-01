# Where does the time go when depot 6 is built (#1188)? Reads the scene on a thread as the loading screen does, builds it,
# then watches the frames until the guards have spawned. Prints ms per stage, the total and the longest frames.
# Measures only. No graphics card time in it: meshes and textures are never uploaded headless.
#   godot --headless --path godot -s res://tools/depot6_build_time.gd              (3 runs, medians)
#   godot --headless --path godot -s res://tools/depot6_build_time.gd -- --runs=1
# It never touches the player's save: user:// is moved to a throwaway folder first.
extends SceneTree

const SCENE := "res://scenes/places/depot6.tscn"
const BUILDER := "res://scripts/depot6/depot6_builder.gd"
const SEED := 1188
const AFTER_FRAMES := 60  # watched after the guards are there
const LIMIT_S := 60.0
const SHOW_MS := 20.0  # smaller stages are summed into one row

func _initialize() -> void:
	var runs := 3
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--runs="):
			runs = maxi(1, int(arg.substr(7)))
		elif arg == "--child":
			runs = 0
	if runs == 0:
		_one_run()
	else:
		_many(runs)

# Each run is its own process: scripts, textures and JSON already in memory would flatter the second one.
func _many(runs: int) -> void:
	var keys: Array[String] = []
	var vals := {}
	for i in runs:
		var out := []
		var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", "res://tools/depot6_build_time.gd", "--", "--child"], out, true)
		var got := 0
		for line in String(out[0]).split("\n"):
			var p := line.strip_edges().split(";")
			if p.size() == 4 and p[0] == "ROW":
				var k := p[1] + ";" + p[2]
				if not vals.has(k):
					keys.append(k)
					vals[k] = []
				(vals[k] as Array).append(float(p[3]))
				got += 1
		print("run %d: exit %d, %d rows" % [i + 1, code, got])
		if code != 0 or got == 0:
			printerr(out[0])
			quit(1)
			return
	var med := {}
	for k in keys:
		var a: Array = vals[k]
		a.sort()
		med[k] = a[a.size() / 2]
	_report(keys, med, runs)
	quit(0)

func _report(keys: Array[String], med: Dictionary, runs: int) -> void:
	var total: float = med["total;build"]
	var sum := 0.0
	var small := 0.0
	var small_n := 0
	print("\nDEPOT6 BUILD TIME, median of %d runs, ms" % runs)
	print("-- stages (main thread) --")
	for k in keys:
		if not k.begins_with("stage;"):
			continue
		var ms: float = med[k]
		sum += ms
		if ms < SHOW_MS:
			small += ms
			small_n += 1
		else:
			print("%-44s %8.0f" % [k.get_slice(";", 1), ms])
	print("%-44s %8.0f" % ["%d small stages (< %.0f ms each)" % [small_n, SHOW_MS], small])
	print("%-44s %8.0f" % ["SUM OF STAGES", sum])
	print("%-44s %8.0f  (sum is %.1f %% of it)" % ["TOTAL BUILD", total, 100.0 * sum / total])
	for group in [["zone", "-- merging per zone (inside 'mesh merging'), >= %.0f ms --" % SHOW_MS], ["info", "-- other numbers --"]]:
		print(group[1])
		for k in keys:
			if k.begins_with(group[0] + ";") and (group[0] != "zone" or float(med[k]) >= SHOW_MS):
				print("%-44s %8.0f" % [k.get_slice(";", 1), med[k]])
	print("DEPOT6 BUILD TIME OK")

func _one_run() -> void:
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", "zlomiarz_buildtime_%d" % OS.get_process_id())
	var tmp := OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(tmp)
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var gs := root.get_node("GameState")
	gs.reset_state()
	gs.state["worldSeed"] = SEED
	seed(SEED)
	await process_frame
	await process_frame

	var t0 := Time.get_ticks_usec()
	ResourceLoader.load_threaded_request(SCENE)
	while ResourceLoader.load_threaded_get_status(SCENE) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await process_frame
	var packed := ResourceLoader.load_threaded_get(SCENE) as PackedScene
	_row("info", "read the scene (on a thread)", _since(t0))

	var builder: GDScript = load(BUILDER)
	builder.set("timing_on", true)
	t0 = Time.get_ticks_usec()
	var scene := packed.instantiate()
	var inst := _since(t0)
	t0 = Time.get_ticks_usec()
	root.add_child(scene)
	current_scene = scene
	var add := _since(t0)

	# The frames after the build: the navmesh bakes on a thread, then is filtered and the guards spawn on the main thread.
	var guards: Node = scene.get("guards")
	var nav: Node = scene.get("nav")
	var start := Time.get_ticks_usec()
	var prev := start
	var left := AFTER_FRAMES
	var frames: Array[float] = []
	var nav_frame := 0.0
	var guard_frame := 0.0
	var was_ready := false
	var was_done := false
	while left > 0 and _since(start) < LIMIT_S * 1000.0:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - prev) / 1000.0
		prev = now
		frames.append(ms)
		if not was_ready and float(nav.get("bake_ms")) > 0.0:
			was_ready = true
			nav_frame = ms
		if not was_done and bool(guards.get("done")):
			was_done = true
			guard_frame = ms
		if was_done:
			left -= 1
		else:
			OS.delay_msec(1)  # headless frames are unpaced: do not starve the bake thread
	if not was_done:
		printerr("DEPOT6 BUILD TIME: the guards never spawned")
		quit(1)
		return

	var stages: Array = builder.get("timing")
	var lapped := 0.0
	for s in stages:
		lapped += float(s[1])
	_row("stage", "instantiate the scene", inst)
	_row("stage", "children _ready (player, sounds, raid...)", add - lapped)
	for s in stages:
		_row("stage", s[0], s[1])
	# Work after the build: what the frames took beyond an idle one.
	var sorted := frames.duplicate()
	sorted.sort()
	var idle: float = sorted[sorted.size() / 2]
	var later := 0.0
	var worst := 0.0
	var over := 0
	for f in frames:
		if f > 50.0:
			over += 1
		if f > idle + 5.0:
			later += f - idle
		worst = maxf(worst, f)
	_row("stage", "frames after the build (navmesh, guards)", later)
	_row("total", "build", inst + add + later)
	var zones: Dictionary = builder.get("timing_zones")
	for n in zones:
		_row("zone", n, zones[n])
	_row("info", "longest frame: the build itself", add)
	_row("info", "longest frame after the build", worst)
	_row("info", "frames after the build over 50 ms", over)
	_row("info", "frame with navmesh filter", nav_frame)
	_row("info", "frame with guards spawning", guard_frame)
	_row("info", "navmesh bake (on a thread, waiting)", float(nav.get("bake_ms")))
	DirAccess.remove_absolute(tmp.path_join("save.json"))
	quit(0)

func _since(t0: int) -> float:
	return (Time.get_ticks_usec() - t0) / 1000.0

func _row(kind: String, label: String, ms: float) -> void:
	print("ROW;%s;%s;%.2f" % [kind, label, ms])
