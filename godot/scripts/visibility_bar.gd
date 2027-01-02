# The visibility bar: the twin of the noise bar (noise_bar.gd), directly under it in the top-left corner, always on in a raid.
# It shows how visible you are right now (1..100, the number sits on the bar; light on you, posture, cover: player_stealth.gd
# `.visibility`, the same number the eye reads), with a pale tick where the eyes of the guard most able to see you would
# just do it (StealthEye.tick["vis"], hud_ticks.gd, #1284). The bar goes red where your visibility reaches the tick: play it without numbers.
# Own CanvasLayer above the retro pass; the Menu hides it with the group "center_dot". Look: bar_paint.gd (shared with the noise bar).
# Numbers: VIS_BAR and NOISE_BAR (the corner and the size) in data/stealth.json. The player makes it (player.gd) as "VisibilityBar".
extends "res://scripts/hud_pixel.gd"

const Sense := preload("res://scripts/stealth_sense.gd")
const BarPaint := preload("res://scripts/bar_paint.gd")

var level := 1             # your visibility on the bar, 1..100
var guard_tick := -1.0     # the lowest guard threshold (visibility level) or -1

var _v: Dictionary
var _n: Dictionary
var _src: Node             # player_stealth.gd: .visibility
var _canvas: Control
var _off := false          # a place with no stealth (the cellar): no bar
var _shown_level := 1.0

func setup(source: Node) -> void:
	_src = source

func _ready() -> void:
	layer = 2
	var d := GameData.load_data("stealth")
	_v = d["VIS_BAR"]
	_n = d["NOISE_BAR"]
	_canvas = BarPaint.canvas(_paint)
	add_child(_canvas)
	add_to_group("center_dot")  # Menu hides it while open and calls refresh() when it closes
	call_deferred("_check_place")

func _check_place() -> void:
	var scene := get_tree().current_scene
	var path := scene.scene_file_path if scene != null else ""
	_off = false
	for p in GameData.load_data("stealth")["EYE_HUD"]["offPlaces"]:
		if path.contains(String(p)):
			_off = true
	refresh()

func refresh() -> void:
	visible = not _off

func _process(delta: float) -> void:
	if not visible or _src == null:
		return
	level = Sense.level(float(_src.visibility))
	var eye := get_parent().get_node_or_null("StealthEye") if get_parent() != null else null
	guard_tick = -1.0
	if eye != null:
		var t: Variant = eye.get("tick")
		if t is Dictionary and (t as Dictionary).has("vis") and float((t as Dictionary)["vis"]) <= 100.0:
			guard_tick = float((t as Dictionary)["vis"])
	_shown_level += (float(level) - _shown_level) * minf(1.0, float(_v["smooth"]) * delta)
	_canvas.queue_redraw()

## Red where your visibility reaches the guard's tick: the real value, not the rounded number written on the bar.
func over_the_tick() -> bool:
	return guard_tick > 0.0 and _src != null and maxf(1.0, float(_src.visibility) * 100.0) >= guard_tick

## How much of the bar is filled, 0..1.
func fill_fraction() -> float:
	return clampf(_shown_level / 100.0, 0.0, 1.0)

func _paint() -> void:
	var size := Vector2(float(_v["size"][0]), float(_v["size"][1]))
	var corner := units(Vector2(float(_n["corner"][0]), float(_n["corner"][1])))
	var origin := Vector2(corner.x, corner.y + float(_n["size"][1]) + float(_v["gap"]))
	var inner := BarPaint.gauge(_canvas, origin, size, fill_fraction(), over_the_tick())
	if guard_tick > 0.0:
		BarPaint.guard_tick(_canvas, inner, guard_tick, float(_v["tickWidth"]))
	BarPaint.texts(_canvas, origin, size, level, String(_v["label"]))
