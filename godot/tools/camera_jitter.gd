# How evenly the first-person camera moves between rendered frames (#701). Needs a real window (NOT --headless):
#   godot --path godot --disable-vsync -s res://tools/camera_jitter.gd
# Depot 6, guards off, 144 fps cap: hold forward + strafe right while turning with synthetic mouse motion (90 deg/s at 144 fps),
# and read the camera as it is about to be drawn, every frame, for 5 s. Prints the share of frames where the camera did not move,
# the spread of the step length (std / mean) and of the yaw step.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const FPS := 144
const YAW_DEG_PER_SEC := 90.0
const WARMUP_SECONDS := 2.0
const MEASURE_SECONDS := 5.0
const STILL := 1e-5

var _player: CharacterBody3D
var _cam: Camera3D
var _motion: InputEventMouseMotion
var _last_pos := Vector3.ZERO
var _last_yaw := 0.0
var _steps: Array[float] = []
var _yaws: Array[float] = []
var _frames := 0
var _floor_frames := 0
var _recording := false
var _first := false   # the first sample shares its frame with the start mark: its step is zero by construction

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = FPS
	_run()

func _run() -> void:
	GameData.load_data("depot6/guards")["enabled"] = false   # nobody grabs you in the middle of the run (in memory only)
	var scene := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	_player = scene.get_node("Player") as CharacterBody3D
	_cam = _player.get_node("Head/Camera3D") as Camera3D
	_player.set_process_input(false)   # the real mouse stays out of it; the synthetic motion goes to the same _input()
	for i in 120:
		await process_frame
	_motion = InputEventMouseMotion.new()
	var sens := float((GameData.load_data("player")["PLAYER"] as Dictionary)["mouseSensitivity"])
	_motion.relative = Vector2(deg_to_rad(YAW_DEG_PER_SEC) / FPS / (0.004 * sens), 0.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Input.action_press("move_forward")
	Input.action_press("move_right")
	process_frame.connect(_turn)
	RenderingServer.frame_pre_draw.connect(_sample)
	await create_timer(WARMUP_SECONDS).timeout
	_last_pos = _cam.global_position
	_last_yaw = _cam.global_rotation.y
	_recording = true
	_first = true
	var t0 := Time.get_ticks_usec()
	await create_timer(MEASURE_SECONDS).timeout
	_recording = false
	var seconds := (Time.get_ticks_usec() - t0) / 1e6
	Input.action_release("move_forward")
	Input.action_release("move_right")
	_report(seconds)
	quit()

func _turn() -> void:
	_player._input(_motion)

# After every _process of the frame: this is what the screen gets.
func _sample() -> void:
	if not _recording:
		return
	var pos := _cam.get_global_transform_interpolated().origin if _cam.is_physics_interpolated_and_enabled() else _cam.global_position
	var yaw := _cam.global_rotation.y
	if _first:
		_first = false
		_last_pos = pos
		_last_yaw = yaw
		return
	_steps.append(pos.distance_to(_last_pos))
	_yaws.append(rad_to_deg(angle_difference(_last_yaw, yaw)))
	_last_pos = pos
	_last_yaw = yaw
	_frames += 1
	if _player.is_on_floor():
		_floor_frames += 1

func _report(seconds: float) -> void:
	if _steps.is_empty() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		print("JITTER FAIL: nothing measured (mouse mode %d, frames %d)" % [Input.mouse_mode, _steps.size()])
		return
	var still := 0
	for s in _steps:
		if s < STILL:
			still += 1
	var st := _stats(_steps)
	var yw := _stats(_yaws)
	print("JITTER frames=%d fps=%.1f on_floor=%.0f%% mean_step_m=%.5f min_step_m=%.5f max_step_m=%.5f" % [
		_frames, _frames / seconds, 100.0 * _floor_frames / _frames, st[0], _steps.min(), _steps.max()])
	print("JITTER not_moving_share=%.1f%% step_cv=%.3f" % [100.0 * still / _steps.size(), st[1] / maxf(st[0], 1e-9)])
	print("JITTER yaw_step_deg mean=%.4f min=%.4f max=%.4f std=%.6f" % [yw[0], _yaws.min(), _yaws.max(), yw[1]])

# [mean, standard deviation]
func _stats(a: Array[float]) -> Array:
	var mean := 0.0
	for x in a:
		mean += x
	mean /= a.size()
	var v := 0.0
	for x in a:
		v += (x - mean) * (x - mean)
	return [mean, sqrt(v / a.size())]
