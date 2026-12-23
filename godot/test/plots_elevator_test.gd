# The space elevator on the allotments (#831): every stage shows its parts and only its colliders; what you hand in at the bench there
# moves the same saved stage the courtyard reads, and the other way round, at the same price; E works from the path; nothing blocks the
# paths; one light at a time; the pictures keep the rules (512 px, 24 colours).
#   godot --headless --path godot -s res://test/plots_elevator_test.gd        prints "PLOTS_ELEVATOR OK"
extends SceneTree

const Elevator := preload("res://scripts/elevator_logic.gd")
const FROM := {"Marking": 0, "Junk": 0, "Stage1_Foundation": 1, "Stage2_Tower": 2, "Stage3_Power": 3, "Stage3_LampLit": 3, "Stage4_Tether": 4,
	"Stage5_Control": 5, "Stage5_WindowLit": 5, "Stage6_Launch": 6, "Stage6_LampLit": 6}  # part -> the stage it stands from; Marking only at 0
const TALL := [1.0, 8.0, 10.0, 10.0, 20.0, 20.0, 21.0]  # metres: at least this high at stage 0..6
const MAX_TRIANGLES := 8000

var _bad := 0
var _gs: Node
var _cfg: Dictionary
var _place: Node3D
var _site: Node3D

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("PLOTS_ELEVATOR FAIL: " + what)

func _go(id: String) -> void:
	if _place != null:
		_place.free()
	root.get_node("Places").set("current", id)
	_place = (load("res://scenes/places/%s.tscn" % id) as PackedScene).instantiate() as Node3D
	root.add_child(_place)
	current_scene = _place
	for i in 20:
		await physics_frame
	_site = _place.get_node("ElevatorSite")

func _run() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.size = Vector2i(1280, 720)  # --headless has a tiny window
	root.get_node("Places").set("autostart", false)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/plots/elevator.json"))
	await process_frame
	await _go("plots")
	_pictures()
	await _stages()
	await _by_hand()
	await _same_everywhere()
	DirAccess.remove_absolute("user://save.json")
	print("PLOTS_ELEVATOR %s" % ("OK" if _bad == 0 else "FAIL"))
	quit(0 if _bad == 0 else 1)

func _pictures() -> void:
	var tris := 0
	for mi: MeshInstance3D in _site.get_node("Look").get_children():
		tris += mi.mesh.get_faces().size() / 3
	print("PLOTS_ELEVATOR: %d triangles with everything standing" % tris)
	_check(tris > 0 and tris < MAX_TRIANGLES, "%d triangles" % tris)
	for part: String in ["ground", "mast", "top"]:
		var img := (load("res://materials/plots/site_elev_%s.png" % part) as Texture2D).get_image()
		var colours := {}
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.5:
					colours[c.to_rgba32()] = true
		_check(maxi(img.get_width(), img.get_height()) <= 512 and img.has_mipmaps() and colours.size() <= 24, "%s: %s, %d colours" % [part, img.get_size(), colours.size()])

func _stages() -> void:
	var look := _site.get_node("Look")
	for n: Node in look.get_children():
		_check(FROM.has(String(n.name)) or n.name == &"LanternLit", "%s belongs to no stage" % n.name)
	for stage in 7:
		_site.call("set_stage", stage)
		await physics_frame
		await physics_frame
		var top := 0.0
		for title: String in FROM:
			var mi := look.get_node(title) as MeshInstance3D
			_check(mi.visible == (stage >= int(FROM[title]) and (title != "Marking" or stage == 0)), "stage %d: %s visible = %s" % [stage, title, mi.visible])
			if mi.visible:
				top = maxf(top, mi.get_aabb().end.y)
		_check(top >= TALL[stage], "stage %d is only %.1f m high" % [stage, top])
		for b: Dictionary in _cfg["bodies"]:
			var shape := _site.get_node("Colliders/" + String(b["name"])).get_child(0) as CollisionShape3D
			_check(shape.disabled == (stage < int(b["from"])), "stage %d: the collider %s is %s" % [stage, b["name"], "off" if shape.disabled else "on"])
		var burning := _site.find_children("*", "Light3D", true, false).filter(func(l: Light3D) -> bool: return l.visible)
		_check(burning.size() == 1 and burning[0] == _site.get("light"), "stage %d: %d lights burn" % [stage, burning.size()])
		_paths(stage)
		print("PLOTS_ELEVATOR: stage %d, %.1f m high, %s" % [stage, top, burning[0].name])
	_solid()
	_site.call("set_stage", 0)

# The player's body goes along every path of the garden as before, with everything standing.
func _paths(stage: int) -> void:
	var p := _place.get_node("Player") as CharacterBody3D
	var paths: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/plots/site.json"))["paths"]
	for path: Dictionary in paths:
		var pts: Array = path["pts"]
		for k in pts.size() - 1:
			var a := Vector3(pts[k][0], 0.05, minf(pts[k][1], 21.0))
			var hit := KinematicCollision3D.new()
			if p.test_move(Transform3D(Basis.IDENTITY, a), Vector3(pts[k + 1][0], 0.05, pts[k + 1][1]) - a, hit):
				_check(not _site.is_ancestor_of(hit.get_collider()), "stage %d: %s stands on a path" % [stage, (hit.get_collider() as Node).name])

# With the whole of it standing the mast, the pole, the posts and the bench stop the player.
func _solid() -> void:
	var p := _place.get_node("Player") as CharacterBody3D
	for t: Array in [["Mast", Vector3(0.4, 0.45, -1.9)], ["PostSE", Vector3(2.82, 0.05, 4.4)], ["PostNW", Vector3(-2.93, 0.05, -4.4)], ["Pole", Vector3(3.38, 0.05, -2.4)], ["Bench", Vector3(-4.5, 0.05, 0.4)], ["Winch", Vector3(1.45, 0.05, 4.0)]]:
		var to: Vector3 = _site.get_node("Colliders/" + String(t[0])).position - t[1]
		var hit := KinematicCollision3D.new()
		var got := p.test_move(Transform3D(Basis.IDENTITY, _site.position + t[1]), Vector3(to.x, 0, to.z), hit)
		_check(got and [String(t[0]), "Slab"].has(String((hit.get_collider() as Node).name)), "%s does not stop you" % t[0])

func _key(code: Key) -> void:
	for on: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = on
		Input.parse_input_event(e)
		await physics_frame
		await physics_frame

# On foot: from the main path to the bench, look at it, E opens the board.
func _by_hand() -> void:
	var p := _place.get_node("Player") as CharacterBody3D
	var bench: Vector3 = _site.position + _site.get_node("Colliders/Bench").position
	p.position = Vector3(1.6, 0.05, 0.8)
	Input.action_press("move_forward")
	var left := 600
	while left > 0 and Vector2(p.position.x - bench.x, p.position.z - bench.z).length() > 1.6:
		_look_at(p, bench)
		await physics_frame
		left -= 1
	Input.action_release("move_forward")
	_check(left > 0, "stuck at %s on the way to the bench" % p.position)
	for i in 30:
		_look_at(p, bench + Vector3(0, 0.45, 0))
		await physics_frame
	await _key(KEY_E)
	var panel := _site.get_node("ElevatorPanel")
	_check(panel.get("is_open"), "E does not open the board from %s" % p.position)
	if panel.get("is_open"):
		panel.call("close")
	var prompts := _site.find_children("*", "Area3D", true, false).filter(func(a: Node) -> bool: return a is Interactable)
	_check(prompts.size() == 1 and prompts[0].prompt_text == "Plac budowy windy", "the prompt is not the courtyard's")

func _look_at(p: Node3D, target: Vector3) -> void:
	var head := p.get_node("Head") as Node3D
	var to := target - head.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())

# Hands in all that the current stage needs, returns what it took.
func _finish_stage() -> Dictionary:
	var needs: Dictionary = Elevator.current_stage(_gs)["needs"]
	var took := {}
	for id: String in needs:
		if id == "money":
			_gs.state["money"] = int(needs[id]) + 7
		else:
			_gs.add_metal(id, float(needs[id]) + 1.0)
		took[id] = snappedf(_site.get_node("ElevatorPanel").call("donate", id), 0.001)
	return took

# Stages 1, 3, 5 are finished here and 2, 4, 6 in the courtyard, over a saved game each time.
func _same_everywhere() -> void:
	_gs.reset_state()
	for n in 6:
		await _go("plots" if n % 2 == 0 else "courtyard")
		_check(int(_site.get("stage")) == n, "%s shows stage %d, the save says %d" % [_place.name, _site.get("stage"), n])
		var needs: Dictionary = Elevator.current_stage(_gs)["needs"]
		var took := _finish_stage()
		for id: String in needs:
			_check(is_equal_approx(took[id], float(needs[id])), "%s: stage %d took %s of %s, not %s" % [_place.name, n + 1, took[id], id, needs[id]])
		_check(Elevator.stage_index(_gs) == n + 1 and int(_site.get("stage")) == n + 1, "%s: after stage %d it stands at %d, saved %d" % [_place.name, n + 1, _site.get("stage"), Elevator.stage_index(_gs)])
		_gs.state = {}
		_gs.load_game()
	await _go("plots")
	_check(int(_site.get("stage")) == 6, "the finished elevator does not stand here")
	# a friend's work: the save changes while you stand here
	_gs.state["elevator"]["stage"] = 3
	for i in 5:
		await process_frame
	_check(int(_site.get("stage")) == 3, "a stage finished by a friend does not show")
