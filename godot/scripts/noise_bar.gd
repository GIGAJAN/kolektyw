# The noise bar (#545): ONE thin bar in the TOP-LEFT corner, on in every raid (the visibility bar, visibility_bar.gd, sits right under
# it; the centre of the screen stays empty). It shows how loud you are right now (1..100, the number sits on the bar) and where the ears of whoever matters
# would just hear you:
#   a pale tick  = the hearing threshold of the guard most able to hear you (StealthEye.tick["noise"], hud_ticks.gd, #1284),
#   a brown tick with a notch = the same for the guards' DOGS (dog_brain.gd tells it every sniff: set_dog),
#   a little dog next to the bar: lit when a dog's nose has you (smell), blinking with raised ears when one hears you.
#   When the dog has no eyes in this game, "sees you" is its nose: scent finds you where a torch and a wall do not matter.
# The bar goes red where your noise reaches a tick, so you can play it without reading the number. A loud floor or the cart can
# make you louder than the full bar (#1254): a threshold up to that is a real one, its tick sits at the bar's full end and red
# compares your real level with it. On concrete a threshold past the bar is out of reach: no tick. Crouched, the dogs near you feed
# the dog's tick and the little dog all the time; standing, walking or running, only a dog that really hears you does.
# Own CanvasLayer above the retro pass (like stealth_eye.gd, which it reads); the Menu hides it with the group "center_dot".
# Look: a chunky gauge in the fat pixels of the picture (hud_pixel.gd, bar_paint.gd shared with the visibility bar), painted by the
# same hand as the eye. The number and the name stand to the right of the bar, so they never cover the fill.
# Numbers: NOISE_BAR in data/stealth.json. The player makes it (player.gd) as a child named "NoiseBar"; dogs find it by that name.
extends "res://scripts/hud_pixel.gd"

const Sense := preload("res://scripts/stealth_sense.gd")
const BarPaint := preload("res://scripts/bar_paint.gd")
const HudTicks := preload("res://scripts/npc/hud_ticks.gd")

var shown := 0.0           # 0..1: how much the bar is faded in (eased over NOISE_BAR.fade seconds when a raid starts)
var level := 1             # the noise level on the bar, 1..100
var guard_tick := -1.0     # the lowest guard threshold (noise level) or -1
var dog_tick := -1.0       # the lowest dog threshold (noise level) or -1
var dog_smells := false    # a dog's nose has you right now
var dog_hears := false     # a dog's ears have you right now

var _n: Dictionary
var _src: Node             # player_stealth.gd: .noise .stance
var _canvas: Control
var _off := false          # a place with no stealth (the cellar): no bar
var _dogs := {}            # dog instance id -> {dist, noise, smell, hear, age (s of game time since it last spoke)}
var _time := 0.0
var _shown_level := 1.0
var _loud := 1.0           # your real noise level, not rounded, past 100 on a loud floor or with the cart: what red compares

func setup(source: Node) -> void:
	_src = source

func _ready() -> void:
	layer = 2
	_n = GameData.load_data("stealth")["NOISE_BAR"]
	_canvas = BarPaint.canvas(_paint)
	add_child(_canvas)
	_canvas.visible = false
	add_to_group("center_dot")  # Menu hides it while open and calls refresh() when it closes
	call_deferred("_check_place")

# Home and the cellar are not raids: nobody listens there.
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

## A dog asks before it does any work for the bar: only while you sneak does it look for you on the bar's behalf.
func wants_dog() -> bool:
	return not _off and _sneaking()

## A dog that hears you while you do not sneak may still say so (it has already done the work).
func wants_heard_dog() -> bool:
	return not _off

## A dog (by its instance id) says where its ears are: {noise: the level at which it would just hear you from where it stands
## (past StealthSense.noise_limit = out of reach), smell: its nose has you, hear: its ears have you}; dist = metres to it.
func set_dog(id: int, dist: float, data: Dictionary) -> void:
	var d := data.duplicate()
	d["dist"] = dist
	d["age"] = 0.0
	_dogs[id] = d
	_pick_dog()

## A dog that has nothing to say (out of range, or you stand and it does not hear) takes itself off the bar.
func clear_dog(id: int) -> void:
	if _dogs.erase(id):
		_pick_dog()

# The dogs that spoke lately, as one (hud_ticks.gd): the lowest threshold, and smell and hear if any of them does.
func _pick_dog() -> void:
	for id in _dogs.keys():
		if float(_dogs[id]["age"]) > float(_n["dogStale"]) + 0.0001:   # the margin: 36 frames of 1/60 s add up to a hair over 0.6
			_dogs.erase(id)   # it stopped telling us (freed, say)
	var best := HudTicks.merge_dogs(_dogs)
	if best.is_empty():
		dog_tick = -1.0
		dog_smells = false
		dog_hears = false
		return
	var need := float(best["noise"])
	dog_tick = need if need <= _tick_limit() else -1.0
	dog_smells = bool(best["smell"])
	dog_hears = bool(best["hear"])

## "none" (no dog near), "idle", "smell", "hear" or "both": what the little dog shows (the tests read it).
func dog_state() -> String:
	if _dogs.is_empty():
		return "none"
	if dog_smells and dog_hears:
		return "both"
	if dog_smells:
		return "smell"
	return "hear" if dog_hears else "idle"

# Thresholds above this get no tick: what your floor lets a step reach, or your noise now (StealthSense.tick_limit).
func _tick_limit() -> float:
	if _src == null:
		return 100.0
	var floor_v: Variant = _src.get("surface")   # a test's stand-in source has none: concrete
	var noise_v: Variant = _src.get("noise")
	return Sense.tick_limit("concrete" if floor_v == null else String(floor_v), 0.0 if noise_v == null else float(noise_v))

func _sneaking() -> bool:
	return _src != null and String(_src.get("stance")) == "crouch"

func _process(delta: float) -> void:
	# Game time, not the computer's clock (#991): a stall or a pause must not age a dog. Also while the bar is hidden.
	for d: Dictionary in _dogs.values():
		d["age"] = float(d["age"]) + delta
	if not visible or _src == null:
		return
	_time += delta
	var target := 1.0   # always on in a raid (home and the cellar are `_off`)
	shown = move_toward(shown, target, delta / maxf(float(_n["fade"]), 0.01))
	_canvas.visible = shown > 0.0
	if not _canvas.visible:
		_dogs.clear()
		_pick_dog()
		return
	_pick_dog()   # also lets a silent dog drop off
	var noise01: float = _src.noise
	var eye := get_parent().get_node_or_null("StealthEye") if get_parent() != null else null
	var lvl := Sense.level(noise01)
	if eye != null:
		lvl = maxi(lvl, mini(100, roundi(float(eye.get("alarm_noise")))))
		var t: Variant = eye.get("tick")
		guard_tick = float((t as Dictionary)["noise"]) if t is Dictionary and (t as Dictionary).has("noise") and float((t as Dictionary)["noise"]) <= _tick_limit() else -1.0
	level = lvl
	var alarm := 0 if eye == null else mini(100, roundi(float(eye.get("alarm_noise"))))
	_loud = maxf(maxf(1.0, noise01 * 100.0), float(alarm))   # unrounded: a threshold has fractions
	_shown_level += (float(lvl) - _shown_level) * minf(1.0, float(_n["smooth"]) * delta)
	_canvas.modulate.a = shown
	_canvas.queue_redraw()

## The colour of the fill: concrete, and warning red where your noise reaches a tick.
func over_a_tick() -> bool:
	return (guard_tick > 0.0 and _loud >= guard_tick) or (dog_tick > 0.0 and _loud >= dog_tick)

## How much of the bar is filled, 0..1.
func fill_fraction() -> float:
	return clampf(_shown_level / 100.0, 0.0, 1.0)

# ---- drawing ---------------------------------------------------------------------------------------------------------

func _paint() -> void:
	var size := Vector2(float(_n["size"][0]), float(_n["size"][1]))
	var origin := units(Vector2(float(_n["corner"][0]), float(_n["corner"][1])))
	var inner := BarPaint.gauge(_canvas, origin, size, fill_fraction(), over_a_tick())
	if dog_tick > 0.0:
		BarPaint.dog_tick(_canvas, inner, dog_tick, float(_n["tickWidth"]))
	if guard_tick > 0.0:
		BarPaint.guard_tick(_canvas, inner, guard_tick, float(_n["tickWidth"]))
	var end := BarPaint.texts(_canvas, origin, size, level, String(_n["label"]))
	var st := dog_state()
	if st != "none":
		var blink := int(floor(_time * float(_n["blinkHz"]) * 2.0)) % 2 == 0
		var lit := st == "smell" or st == "both" or (st == "hear" and blink)
		BarPaint.dog(_canvas, Vector2(end + 8.0, origin.y - 3.0), lit, dog_smells, dog_hears and blink)
