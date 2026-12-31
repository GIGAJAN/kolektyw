# The watcher of the full-run audit (tools/full_run.gd, #1080): samples the camera and the player every drawn frame and
# writes down what a person would call a fault: the view jumping or turning by itself, the lens inside something solid,
# walking keys held while you stay put, the "[E]" line flickering. Numbers only: nothing in the game is changed.
extends RefCounted

const JUMP_M := 0.05      # a change of the camera's speed between two frames, in metres
const TURN_DEG := 3.0     # a turn nobody asked for, per frame
const LENS_M := 0.08      # the corner of the near plane is 0.076 m from the lens (near 0.05, 59 deg, 16:9)

var tree: SceneTree
var events: Array = []
var shortcuts: Array = []   # everything the script did that a player could not do (#1199)
var segment := ""
var steps: Array = []
var trace: Array = []       # [frame, camera y, feet y] while `tracing`
var tracing := false
var turned := 0.0           # radians of look asked for since the last frame
var frame := 0
var player: CharacterBody3D
var _cam: Camera3D
var _prev := Vector3.ZERO
var _prev_d := Vector3.ZERO
var _prev_fwd := Vector3.FORWARD
var _skip := 3
var _clip := ""
var _still := 0.0
var _last_pos := Vector3.ZERO
var _aim_log: Array = []
var _aimed: Object = null
var _health := "{  }"
var _lens := PhysicsShapeQueryParameters3D.new()

func _init(t: SceneTree) -> void:
	tree = t
	var s := SphereShape3D.new()
	s.radius = LENS_M
	_lens.shape = s
	_lens.collision_mask = 1
	t.process_frame.connect(_sample)

func step_begin(id: String, title: String) -> void:
	steps.append({"id": id, "title": title, "from": frame, "to": frame, "ok": true, "notes": [], "causes": [], "ended": false})
	print("RUN step %s frame %d" % [id, Engine.get_process_frames()])
	skip()

func step_end(ok: bool = true) -> void:
	if steps.is_empty():
		return
	var s: Dictionary = steps.back()
	s["to"] = frame
	s["ok"] = bool(s["ok"]) and ok
	s["ended"] = true
	print("RUN done %s ok=%s frames=%d" % [s["id"], s["ok"], frame - int(s["from"])])

# The step did not do what it is there for: it ends red, with the reason, even if the script goes on by a shortcut.
func fail(cause: String) -> void:
	if steps.is_empty():
		return
	var s: Dictionary = steps.back()
	s["ok"] = false
	if not (s["causes"] as Array).has(cause):
		(s["causes"] as Array).append(cause)
	print("RUN problem %s/%s: %s" % [segment, s["id"], cause])

func note(text: String) -> void:
	if not steps.is_empty():
		(steps.back()["notes"] as Array).append(text)
	print("RUN note %s" % text)

# Honest play or say so: every teleport, prepared save and direct call goes through here, one greppable line each.
func shortcut(what: String) -> void:
	var step: String = "-" if steps.is_empty() else String(steps.back()["id"])
	shortcuts.append({"segment": segment, "step": step, "what": what})
	print("RUN shortcut %s/%s: %s" % [segment, step, what])

func event(kind: String, value: float, what: String = "") -> void:
	var at := player.global_position if is_instance_valid(player) else Vector3.ZERO
	events.append({"step": "" if steps.is_empty() else steps.back()["id"], "frame": Engine.get_process_frames(), "kind": kind,
		"value": snappedf(value, 0.001), "at": [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)], "what": what})
	print("RUN event %s %.3f at %s %s" % [kind, value, at.snapped(Vector3.ONE * 0.01), what])

# A place change, a screen opening or a script's own teleport is not a camera fault.
func skip(n: int = 3) -> void:
	_skip = maxi(_skip, n)

func _sample() -> void:
	frame += 1
	var cam := tree.root.get_camera_3d()
	if cam == null or not cam.is_inside_tree():
		skip()
		return
	var pos := cam.global_position
	var fwd := -cam.global_basis.z
	var walking := is_instance_valid(player) and player.is_inside_tree() and player.get_node_or_null("Head/Camera3D") == cam
	if cam != _cam:
		_cam = cam
		skip()
	var d := pos - _prev
	if _skip > 0:
		_skip -= 1
		d = Vector3.ZERO
	else:
		var a := (d - _prev_d).length()
		if d.length() < 1.5 and a > JUMP_M:
			event("jump", a, "walking" if walking else "screen")
		var turn := rad_to_deg(fwd.angle_to(_prev_fwd)) - rad_to_deg(absf(turned))
		if walking and turn > TURN_DEG:
			event("turn", turn)
	_prev_d = d
	_prev = pos
	_prev_fwd = fwd
	turned = 0.0
	if tracing and walking:
		trace.append([frame, pos.y, player.global_position.y])
	_lens_check(cam, pos, walking)
	if walking:
		var h := str(tree.root.get_node("GameState").state["health"])
		if h != _health:
			_health = h
			event("health", 0.0, h)
		_stuck_check()
		_prompt_check()

func _lens_check(cam: Camera3D, pos: Vector3, walking: bool) -> void:
	_lens.transform = Transform3D(Basis.IDENTITY, pos)
	_lens.exclude = [player.get_rid()] if is_instance_valid(player) else []
	var hits := cam.get_world_3d().direct_space_state.intersect_shape(_lens, 1)
	var name := ""
	if not hits.is_empty():
		var c: Node = hits[0]["collider"]
		name = str(c.get_path()).trim_prefix("/root/")
	if name != "" and _clip == "":
		event("lens_in_solid", LENS_M, name + ("" if walking else " (screen view)"))
	_clip = name

func _stuck_check() -> void:
	var keys := Input.is_action_pressed("move_forward") or Input.is_action_pressed("move_back") \
		or Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right")
	if not keys or Input.is_action_pressed("lean") or tree.paused or not player.is_physics_processing():
		_still = 0.0
		_last_pos = player.global_position
		return
	_still += 1.0 / 60.0
	if player.global_position.distance_to(_last_pos) > 0.15:
		_still = 0.0
		_last_pos = player.global_position
	elif _still > 0.75:
		var hit := ""
		for i in player.get_slide_collision_count():
			var c := player.get_slide_collision(i).get_collider() as Node
			if c != null:
				hit += " " + str(c.get_path()).trim_prefix("/root/")
		event("stuck", _still, hit)
		_still = -2.0

func _prompt_check() -> void:
	var now: Object = player.aimed
	if now == _aimed:
		return
	_aimed = now
	_aim_log.append(frame)
	while not _aim_log.is_empty() and frame - int(_aim_log[0]) > 60:
		_aim_log.pop_front()
	if _aim_log.size() >= 5:
		event("prompt_flicker", _aim_log.size(), "" if now == null else str(now.get("prompt_text")))
		_aim_log.clear()

func save(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"steps": steps, "events": events, "shortcuts": shortcuts, "trace": trace, "frames": frame}))
	f.close()
