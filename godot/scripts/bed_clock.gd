# The stool by the bed (#681): a wind-up alarm clock with two bells, a candle stub in a tin, a glass with old tea. The black
# hands show the game's time; the red one is the alarm. A sleep is chosen here: the alarm on the "morning" or on the "evening"
# mark, or a nap: a nail stuck in the candle, which drops into the tin when the wax has burnt down to it.
# Only the things and where the choices are; what sleeping does is bed_station.gd, the walk up walk_up_view.gd, the paint
# bed_clock_art.gd. Local space: the floor under the middle of the stool is 0, x right, y up, +z towards you.
extends Node3D

const Art := preload("res://scripts/bed_clock_art.gd")
const Kit := preload("res://scripts/prop_kit.gd")
const TOP := 0.46         # height of the seat
const R := 0.06           # the clock's case
const CLOCK := Vector3(-0.005, TOP + 0.077, 0.0)
const CANDLE := Vector3(0.128, TOP, 0.045)

var _hour: Node3D
var _minute: Node3D
var _alarm: Node3D
var _flame: Node3D
var _light: OmniLight3D
var _clock: Node3D
var _marks := {}          # "morning" / "evening" -> hour of the alarm
var _alarm_to := 0.0
var _t := 0.0
var _now := -1.0

func build(cfg: Dictionary, marks: Dictionary) -> void:
	_marks = marks
	_stool()
	_clock = Kit.node(self, CLOCK, Vector3(-9, 3, -1.5))
	_body()
	for id: String in _marks:   # a strip of sticking plaster on the rim says what each mark is for
		var p := _tab(id)
		Kit.quad(_m("tab", true), p.at + Vector3(-p.half.x, p.half.y, 0), Vector3(p.half.x * 2.0, 0, 0), Vector3(0.001, -p.half.y * 2.0, 0), _clock, Rect2(0, 0.0 if id == "morning" else 0.5, 1, 0.5))
		var a := _angle(_marks[id])
		Kit.quad(Kit.glow(Palette.EYE_VEIN_DARK), Vector3(sin(a), cos(a), 0) * 0.0535 + Vector3(-0.0022, 0.0022, 0.0237), Vector3(0.0044, 0, 0), Vector3(0, -0.0044, 0), _clock)
	_candle(cfg["candleLight"])
	_glass()
	Kit.merge(self, [_hour, _minute, _alarm, _flame])
	_alarm_to = _angle(_marks.values()[0])
	_alarm.rotation.z = -_alarm_to

func _m(n: String, see_through := false) -> StandardMaterial3D:
	return Kit.mat(Art.DIR + n + ".png", see_through)

static func _angle(hour: float) -> float:   # clockwise from 12
	return fposmod(hour, 12.0) / 12.0 * TAU

func _stool() -> void:
	var m := _m("stool")
	Kit.box(m, Vector3(0, TOP - 0.014, 0), Vector3(0.36, 0.028, 0.32), self, Rect2(0, 0, 1, 0.75))
	var leg := Rect2(0, 0.76, 0.5, 0.24)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			Kit.bar(m, Vector3(x * 0.135, TOP - 0.028, z * 0.115), Vector3(x * 0.165, 0.0, z * 0.14), 0.036, self, leg)
		Kit.bar(m, Vector3(x * 0.152, 0.17, -0.13), Vector3(x * 0.152, 0.175, 0.13), 0.022, self, leg)
	Kit.box(m, Vector3(0, TOP - 0.055, 0.115), Vector3(0.27, 0.05, 0.016), self, Rect2(0, 0.76, 1, 0.24))

func _body() -> void:
	Kit.turned(_m("tin"), [[-0.03, 0.0], [-0.03, R * 0.86], [-0.024, R * 0.98], [0.018, R]], 20, _clock)
	Kit.turned(_m("bell"), [[0.018, R], [0.021, R * 1.06], [0.027, R * 1.05], [0.0275, R * 0.96], [0.0225, R * 0.94]], 20, _clock, Rect2(0, 0, 1, 0.3))
	Kit.cut(_m("face"), Kit.round_outline(R * 0.96, 20), 0.0225, Rect2(-R, -R, R * 2.0, R * 2.0), _clock)
	for x: float in [-1.0, 1.0]:
		Kit.bar(_m("bell"), Vector3(x * 0.03, -0.05, 0.004), Vector3(x * 0.042, -0.0755, 0.012), 0.008, _clock, Rect2(0, 0, 0.3, 0.3))
		Kit.bar(_m("bell"), Vector3(x * 0.028, 0.05, -0.004), Vector3(x * 0.034, 0.066, -0.004), 0.006, _clock, Rect2(0, 0, 0.3, 0.3))
		var b := Kit.node(_clock, Vector3(x * 0.0345, 0.064, -0.004), Vector3(-90.0, 0.0, 0.0))
		b.rotation_degrees.y = x * 24.0
		b.basis = Basis(Vector3.BACK, deg_to_rad(-x * 24.0)) * Basis(Vector3.RIGHT, -PI * 0.5)   # +z of the turned part = up
		Kit.turned(_m("bell"), [[0.0, 0.0285], [0.008, 0.0275], [0.016, 0.023], [0.022, 0.014], [0.0245, 0.0045], [0.029, 0.004], [0.029, 0.0]], 12, b, Rect2(0, 0.3, 1, 0.7))
	Kit.bar(_m("bell"), Vector3(0, 0.058, -0.004), Vector3(0.004, 0.083, -0.004), 0.004, _clock, Rect2(0, 0, 0.3, 0.3))
	Kit.box(_m("bell"), Vector3(0.004, 0.085, -0.004), Vector3(0.017, 0.009, 0.009), _clock, Rect2(0.3, 0, 0.3, 0.3))
	var last := Vector3(-0.043, 0.078, -0.006)
	for q: Vector3 in [Vector3(-0.036, 0.106, -0.008), Vector3(-0.012, 0.117, -0.009), Vector3(0.014, 0.1165, -0.009), Vector3(0.037, 0.104, -0.008), Vector3(0.043, 0.078, -0.006)]:
		Kit.bar(_m("bell"), last, q, 0.0055, _clock, Rect2(0, 0, 0.3, 0.3))
		last = q
	# Hands: hour, minute, and the red one of the alarm under them
	_alarm = _hand([Vector2(-0.0016, -0.008), Vector2(-0.0013, 0.021), Vector2(-0.0052, 0.021), Vector2(0, 0.0335), Vector2(0.0052, 0.021), Vector2(0.0013, 0.021), Vector2(0.0016, -0.008)], 0.0245, "red")
	_hour = _hand([Vector2(-0.002, -0.01), Vector2(-0.0036, 0.016), Vector2(0, 0.031), Vector2(0.0036, 0.016), Vector2(0.002, -0.01)], 0.0256, "black")
	_minute = _hand([Vector2(-0.0016, -0.013), Vector2(-0.0024, 0.02), Vector2(0, 0.0505), Vector2(0.0024, 0.02), Vector2(0.0016, -0.013)], 0.0267, "black")
	Kit.turned(_m("bell"), [[0.0235, 0.0045], [0.0285, 0.0042], [0.0295, 0.0]], 8, _clock, Rect2(0, 0, 0.3, 0.3))

func _hand(shape: Array, z: float, paint: String) -> Node3D:
	var n := Kit.node(_clock, Vector3.ZERO)
	Kit.cut(_m("hands"), PackedVector2Array(shape), z, Rect2(-0.036 if paint == "red" else -0.012, -0.014, 0.048, 0.068), n).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func _candle(light: Dictionary) -> void:
	var n := Kit.node(self, CANDLE, Vector3(0, -8, 0))
	var up := Kit.node(n, Vector3.ZERO, Vector3(-90, 0, 0))
	Kit.turned(_m("can"), [[0.0005, 0.0], [0.0005, 0.036], [0.027, 0.0365], [0.027, 0.0345], [0.005, 0.034], [0.005, 0.0]], 14, up)
	Kit.turned(_m("wax"), [[0.005, 0.02], [0.012, 0.0135], [0.05, 0.0125], [0.054, 0.0105], [0.051, 0.0]], 9, up)
	Kit.bar(_m("hands"), Vector3(0, 0.05, 0), Vector3(0.001, 0.061, 0), 0.002, n, Rect2(0, 0, 0.3, 1))
	Kit.bar(_m("bell"), Vector3(-0.006, 0.033, 0.009), Vector3(-0.026, 0.0345, 0.024), 0.0026, n, Rect2(0, 0, 0.3, 0.3))   # the nail
	Kit.box(_m("bell"), Vector3(-0.0268, 0.0345, 0.0246), Vector3(0.006, 0.006, 0.0022), n, Rect2(0, 0, 0.3, 0.3), Vector3(0, -40, 0))
	Kit.quad(_m("tab", true), Vector3(-0.0245, 0.0245, 0.0372), Vector3(0.049, 0, 0), Vector3(0.0006, -0.021, 0), n, Rect2(0, 0.5, 1, 0.5))
	_flame = Kit.node(n, Vector3(0.001, 0.0555, 0))
	var fire := Kit.mat(Art.DIR + "flame.png", true).duplicate() as StandardMaterial3D
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	Kit.quad(fire, Vector3(-0.007, 0.028, 0), Vector3(0.014, 0, 0), Vector3(0, -0.028, 0), _flame).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.visible = false
	_light = Kit.lamp(n, Vector3(0, 0.085, 0.012), Palette.FIRE, light)

func _glass() -> void:   # a faceted canteen glass, tea dried to a ring in it
	var up := Kit.node(self, Vector3(-0.128, TOP, -0.085), Vector3(-90, 0, 0))
	var m := _m("glass").duplicate() as StandardMaterial3D
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	Kit.turned(m, [[0.001, 0.0], [0.001, 0.024], [0.075, 0.0315], [0.088, 0.032]], 10, up).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Kit.turned(_m("tin"), [[0.006, 0.0235], [0.016, 0.0245], [0.016, 0.0]], 10, up, Rect2(0, 0.9, 1, 0.1))
	Kit.bar(_m("bell"), Vector3(-0.122, TOP + 0.01, -0.09), Vector3(-0.1, TOP + 0.13, -0.1), 0.004, self, Rect2(0, 0, 0.3, 0.3))   # a spoon left in it

# ---- what it shows ----

# The hands step once a minute and throw no shadow: anything that moves makes the stove's light draw its shadows anew.
func show_time(minutes: float) -> void:
	minutes = floorf(minutes)
	if minutes == _now:
		return
	_now = minutes
	_hour.rotation.z = -_angle(minutes / 60.0)
	_minute.rotation.z = -fposmod(minutes, 60.0) / 60.0 * TAU

# The hours of the picture: where the hands point now, 0..12 and 0..60 (for the test).
func reads() -> Vector2:
	return Vector2(fposmod(-_hour.rotation.z, TAU) / TAU * 12.0, fposmod(-_minute.rotation.z, TAU) / TAU * 60.0)

func alarm_reads() -> float:
	return fposmod(_alarm_to, TAU) / TAU * 12.0

func choose(id: String, now := false) -> void:
	_flame.visible = id == "short"
	_light.visible = id == "short"
	if _marks.has(id):
		_alarm_to = _angle(_marks[id])
	if now:
		_alarm.rotation.z = -_alarm_to

func _process(delta: float) -> void:
	if _alarm.rotation.z != -_alarm_to:
		_alarm.rotation.z = move_toward(_alarm.rotation.z, -_alarm_to, delta * 3.0)
	if _flame.visible:
		_t += delta
		_flame.scale = Vector3(1.0, 1.0 + 0.12 * sin(_t * 9.0) + 0.06 * sin(_t * 23.0), 1.0)

func _tab(id: String) -> Dictionary:
	var a := _angle(_marks[id])
	var half := Vector2(0.0275 if id == "evening" else 0.0195, 0.0098)
	var d := Vector3(sin(a), cos(a), 0)
	return {"at": d * R * 0.99 + Vector3((half.x - 0.003) * signf(d.x), 0, 0.0285), "half": half}

# The choices as controls of world_screen.gd, in the order the arrows walk.
func controls(words: Dictionary) -> Array:
	var out: Array = []
	for id: String in _marks:
		var t := _tab(id)
		var plate: Vector3 = _clock.global_transform * (t.at as Vector3)
		out.append({"id": id, "kind": "button", "at": plate, "half": (t.half as Vector2) + Vector2(0.004, 0.003), "plate": {"at": plate, "half": t.half, "text": words[id]}})
	var tin := global_transform * (CANDLE + Vector3(-0.004, 0.0137, 0.0375))
	out.append({"id": "short", "kind": "button", "at": global_transform * (CANDLE + Vector3(0, 0.035, 0.01)), "half": Vector2(0.04, 0.045), "plate": {"at": tin, "half": Vector2(0.0245, 0.0105), "text": words["short"]}})
	return out
