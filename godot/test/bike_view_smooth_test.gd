# The rider's eye between physics ticks, in turns, on a screen faster than the 60 ticks a second (#1178 audit, A4).
# The eye leans to the side with the bike (0.14-0.28 m). Blended in the body's frame, which only turns on ticks, that
# offset swung ahead of the blended turn and one drawn frame in every tick came 2.4-2.7 mm short. ride_bike.gd now
# keeps the offset on the camera and turns it back with the view (_set_head).
#   godot --headless --path godot -s res://test/bike_view_smooth_test.gd --fixed-fps 144      (and 240)
# A slalom at cruise and a full-lock circle at 1.5 m/s, in the open. Every drawn frame: how far the eye went.
# Between two ticks the eye is drawn at an even pace (along a very slight arc: the lean offset turns with the view), so
# (a) all steps inside one tick are the same within 0.15 mm and (b) a step across a tick lies between the paces of the
# two ticks it joins, within 0.15 mm: the saw was one step in every tick 2.4 mm outside that. (c) no step turns back. (d) no step is more than 1 mm off the steps around it
# (a tick's worth each side): what is left there is the eye really speeding up or slowing as the lean begins, 60
# times a second, not a saw. The eye's steady step is a little under speed / fps in a turn: it rides the inside of the curve.
# Prints the worst values and "BIKE VIEW OK" (exit 0) or "BIKE VIEW FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const RideBike := preload("res://scripts/ride_bike.gd")
const GameData := preload("res://scripts/game_data.gd")

var _player: CharacterBody3D
var _bike: Node3D
var _eyes: Array[Vector3] = []
var _tick_of: Array[int] = []
var _on := false

class Probe extends Node:   # after every other _process of the frame: what is really drawn
	var each: Callable
	func _process(_d: float) -> void:
		each.call()

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	_run.call_deferred()

func _fail(why: String) -> void:
	print("BIKE VIEW FAIL: ", why)
	quit(1)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _frame() -> void:
	if _on:
		_eyes.append(root.get_viewport().get_camera_3d().global_position)
		_tick_of.append(Engine.get_physics_frames())

func _keys(held: Array) -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right"]:
		if held.has(a):
			Input.action_press(a)
		else:
			Input.action_release(a)

# [worst spread of the steps inside one tick (m), worst a step across a tick lies outside the two paces it joins (m),
#  steps that turn back, worst difference from the steps around it (m), the mean step (m), frames]
func _judge(fps: float) -> Array:
	var steps: Array[float] = []
	var inside: Array[bool] = []   # both ends of the step were drawn in the same tick
	var back := 0
	for i in range(1, _eyes.size()):
		steps.append(_eyes[i].distance_to(_eyes[i - 1]))
		inside.append(_tick_of[i] == _tick_of[i - 1])
		if i > 1 and (_eyes[i] - _eyes[i - 1]).dot(_eyes[i - 1] - _eyes[i - 2]) < 0.0:
			back += 1
	var uneven := 0.0
	var saw := 0.0
	for i in steps.size():
		if inside[i] and i > 0 and inside[i - 1]:
			uneven = maxf(uneven, absf(steps[i] - steps[i - 1]))
		if not inside[i] and i > 0 and i < steps.size() - 1 and inside[i - 1] and inside[i + 1]:
			saw = maxf(saw, maxf(minf(steps[i - 1], steps[i + 1]) - steps[i], steps[i] - maxf(steps[i - 1], steps[i + 1])))
	var half := maxi(1, roundi(fps / 60.0))   # a tick's worth of frames each side
	var worst := 0.0
	var mean := 0.0
	for i in steps.size():
		mean += steps[i] / steps.size()
		if i < half or i >= steps.size() - half:
			continue
		var around := 0.0
		for k in range(i - half, i + half + 1):
			around += steps[k] / (2 * half + 1)
		worst = maxf(worst, absf(steps[i] - around))
	return [uneven, saw, back, worst, mean, steps.size()]

func _run() -> void:
	root.get_node("Places").autostart = false
	root.get_node("GameState").reset_state()
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 1, 600)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(0, -0.5, 0)
	world.add_child(ground)
	_player = PlayerScene.instantiate() as CharacterBody3D
	_player.position = Vector3(-1.6, 0.02, 0.6)
	world.add_child(_player)
	_bike = RideBike.stand(world, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO))
	_bike.set("cfg", (GameData.load_data("bike")["BIKE"] as Dictionary).duplicate(true))
	await _ticks(20)
	if not _bike.call("mount", _player):
		return _fail("could not get on")
	_bike.set("head_yaw", 0.0)
	var probe := Probe.new()
	probe.process_priority = 10000
	probe.each = _frame
	root.add_child(probe)
	var said: Array = []
	var fps := 0.0
	for ride: Array in [["slalom at cruise", 5.5, [[["move_forward"], 300]], [[["move_forward", "move_left"], 70], [["move_forward", "move_right"], 140], [["move_forward", "move_left"], 140], [["move_forward", "move_right"], 70]]],
			["full-lock circle at 1.5 m/s", 1.5, [[["move_forward", "move_left"], 300]], [[["move_forward", "move_left"], 300]]]]:
		(_bike.get("cfg") as Dictionary)["cruiseSpeed"] = float(ride[1])
		_keys(["move_back"])
		await _ticks(120)
		for part: Array in ride[2]:   # up to speed first
			_keys(part[0])
			await _ticks(int(part[1]))
		_eyes.clear()
		_tick_of.clear()
		_on = true
		var t0 := Engine.get_physics_frames()
		var leaned := 0.0
		for part: Array in ride[3]:
			_keys(part[0])
			for i in int(part[1]):
				await physics_frame
				leaned = maxf(leaned, absf(float(_bike.get("lean"))))
		_on = false
		fps = _eyes.size() * 60.0 / float(Engine.get_physics_frames() - t0)
		if fps < 100.0:
			return _fail("%.0f drawn frames a second: run it with --fixed-fps 144 or 240" % fps)
		var got := _judge(fps)
		var speed := float(_bike.get("speed"))
		if float(got[0]) > 0.00015 or float(got[1]) > 0.00015 or int(got[2]) > 0 or float(got[3]) > 0.001 or rad_to_deg(leaned) < 3.0:
			return _fail("%s at %.0f fps: steps inside a tick differ by %.3f mm (at most 0.15), a step across a tick is %.3f mm outside the paces it joins (at most 0.15), %d steps turn back, a step is %.2f mm off the steps around it (at most 1), mean step %.2f mm (speed / fps = %.2f mm), leaned %.1f deg" % [
					ride[0], fps, float(got[0]) * 1000.0, float(got[1]) * 1000.0, got[2], float(got[3]) * 1000.0, float(got[4]) * 1000.0, speed / fps * 1000.0, rad_to_deg(leaned)])
		said.append("%s (leaning up to %.1f deg): %d frames, steps inside a tick within %.4f mm, across a tick %.4f mm outside the paces joined, none turn back, worst %.3f mm off the steps around it; mean step %.2f mm (speed / fps = %.2f mm)" % [
				ride[0], rad_to_deg(leaned), got[5], float(got[0]) * 1000.0, float(got[1]) * 1000.0, float(got[3]) * 1000.0, float(got[4]) * 1000.0, speed / fps * 1000.0])
	print("OK at %.0f drawn frames a second: %s" % [fps, "; ".join(said)])
	print("BIKE VIEW OK")
	quit(0)
