# The drunk's eye (#322, Godot port #526): the stealth hint under the crosshair, shown ONLY while you are crouched (almost transparent,
# fading in and out), in every raid place. The noise and visibility bars (noise_bar.gd, visibility_bar.gd) sit in the top-left corner.
# It shows what the guards will read (player_stealth.gd, the numbers of stealth_sense.gd), without words or numbers:
#   how OPEN the eye is = your visibility (against the lowest guard threshold once there are guards: `set_tick`; until then
#   against nothing, so a dark crouch is a slit and a lit spot is wide open);
#   the veins THROB with your noise, the eye twitches 1 px on a loud step, the red lid rims flash above the guard's hearing threshold;
#   a fire-orange frame = "they would notice you now"; the pupil shrinks in strong light; it blinks slowly by itself, like someone
#   who has had a few. Drawing: stealth_eye_draw.gd. Numbers: EYE_HUD in data/stealth.json. Plan: docs/EYE_HUD.md.
# Own CanvasLayer above the retro pass (like interact_hud.gd); the Menu hides it with the group "center_dot" and calls refresh().
extends CanvasLayer

const GameData := preload("res://scripts/game_data.gd")
const Sense := preload("res://scripts/stealth_sense.gd")
const Draw := preload("res://scripts/stealth_eye_draw.gd")

var tick := {}            # optional, from a guard: {"vis": level 1..100, "noise": level 1..100} at which he would just notice you; {} = nobody near
var alarm_noise := 0.0    # 0..100: a shot or a shout still ringing, so the eye tells one story

var _e: Dictionary
var _src: Node            # player_stealth.gd: .visibility .noise .beam
var _rect: TextureRect
var _draw: Draw
var _fade := 0.0          # 0..1: how much the eye is faded in (only while crouched), eased over EYE_HUD.fade seconds
var _alpha := 0.0         # the see-through level of the eye before the fade
var _off := false         # a place with no stealth (the cellar): no eye
var _since := 99.0        # s since the last redraw
var _time := 0.0
var _open := 0.45         # smoothed, so a tired lid follows the numbers slowly
var _redness := 0.0
var _last_noise := 0
var _twitch := 0.0
var _rim_flash := 0.0
var _noise_over := false
var _until_blink := 5.0
var _blink_t := -1.0
var _blink_double := false
var _blink_now := 0.0

func setup(source: Node) -> void:
	_src = source

func _ready() -> void:
	layer = 2
	_e = GameData.load_data("stealth")["EYE_HUD"]
	_draw = Draw.new()
	var size := Vector2(float(_e["size"][0]), float(_e["size"][1]))
	_rect = TextureRect.new()
	_rect.texture = _draw.texture
	_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # hard pixels
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_CENTER)
	_place(size, 0.0)
	_rect.modulate.a = 0.0
	_rect.visible = false
	add_child(_rect)
	_until_blink = _next_blink()
	add_to_group("center_dot")  # Menu hides it while open and calls refresh() when it closes
	call_deferred("_check_place")

# Under the crosshair: `below` px down from the centre, `shift` px sideways (the twitch and the little wobble).
func _place(size: Vector2, shift: float) -> void:
	var below := float(_e["below"])
	_rect.offset_left = -size.x / 2.0 + shift
	_rect.offset_right = size.x / 2.0 + shift
	_rect.offset_top = below
	_rect.offset_bottom = below + size.y

# Home and the cellar are not raids: nobody listens there.
func _check_place() -> void:
	var scene := get_tree().current_scene
	var path := scene.scene_file_path if scene != null else ""
	_off = false
	for p in _e["offPlaces"]:
		if path.contains(String(p)):
			_off = true
	refresh()

func refresh() -> void:
	visible = not _off

## The lowest threshold levels of the guards that matter, each figure on its own (hud_ticks.gd); {} = none near, the eye stays calm.
func set_tick(t: Dictionary) -> void:
	tick = t

## He hears you right now: your REAL noise (past 100 on a loud floor or with the cart, #1254) against his threshold.
func hearing_over() -> bool:
	if _src == null or not tick.has("noise"):
		return false
	var loud := maxf(maxf(1.0, float(_src.noise) * 100.0), float(mini(100, roundi(alarm_noise))))   # unrounded: a threshold has fractions
	return loud >= float(tick["noise"])

## He sees you right now: your REAL visibility, not the rounded level, against his threshold.
func seeing() -> bool:
	if _src == null or not tick.has("vis") or float(tick["vis"]) > 100.0:
		return false
	return maxf(1.0, float(_src.visibility) * 100.0) >= float(tick["vis"])

func _next_blink() -> float:
	var r: Array = _e["blinkEvery"]
	return float(r[0]) + randf() * (float(r[1]) - float(r[0]))

func _blink_length(double: bool) -> float:
	var one := float(_e["blinkClose"]) + float(_e["blinkHold"]) + float(_e["blinkOpen"])
	return one * (2.0 if double else 1.0) + (0.15 if double else 0.0)

# How shut the lid is during a blink that began `bt` seconds ago (0 open .. 1 shut). A double blink is two in a row.
func _blink_amount(bt: float, double: bool) -> float:
	var close := float(_e["blinkClose"])
	var hold := float(_e["blinkHold"])
	var opening := float(_e["blinkOpen"])
	var one := close + hold + opening
	var best := 0.0
	for start in ([0.0, one + 0.15] if double else [0.0]):
		var l: float = bt - float(start)
		var a := 0.0
		if l >= 0.0 and l < close:
			a = sin(l / close * PI / 2.0)
		elif l >= close and l < close + hold:
			a = 1.0
		elif l >= close + hold and l < one:
			a = 1.0 - sin((l - close - hold) / opening * PI / 2.0)
		best = maxf(best, a)
	return best * float(_e["blinkDepth"])

func _process(delta: float) -> void:
	if not visible or _src == null:
		return
	# Only while crouched: fade in and out, and do no drawing work while it is gone.
	var crouched := String(_src.get("stance")) == "crouch"
	_fade = move_toward(_fade, 1.0 if crouched else 0.0, delta / maxf(float(_e["fade"]), 0.01))
	_rect.visible = _fade > 0.0
	if _fade <= 0.0:
		_since = 99.0   # redraw at once when it comes back
		return
	_rect.modulate.a = _alpha * _fade
	_time += delta
	_since += delta
	# The slow drunk blink: the timer only runs while no blink is going on.
	if _blink_t >= 0.0:
		_blink_t += delta
		if _blink_t > _blink_length(_blink_double):
			_blink_t = -1.0
			_blink_now = 0.0
			_until_blink = _next_blink()
		else:
			_blink_now = _blink_amount(_blink_t, _blink_double)
	else:
		_until_blink -= delta
		if _until_blink <= 0.0:
			_blink_t = 0.0
			_blink_double = randf() < float(_e["blinkDouble"])
	_twitch = maxf(0.0, _twitch - delta)
	_rim_flash = maxf(0.0, _rim_flash - delta)
	var blinking := _blink_t >= 0.0
	if _since < float(_e["redrawEvery"]) and not (blinking and _since >= 1.0 / 30.0):
		return  # 10 redraws a second, 30 during a blink
	var step := minf(_since, 0.25)
	_since = 0.0

	var vis01: float = _src.visibility
	var vis_level := Sense.level(vis01)
	var noise_level := maxi(Sense.level(_src.noise), mini(100, roundi(alarm_noise)))
	# A guard "matters" for the lid as before (one of his figures on the scale); a far one who could only hear a loud run does not.
	var has_tick := tick.has("vis") and tick.has("noise") and (float(tick["vis"]) <= 100.0 or float(tick["noise"]) <= 100.0)
	var seen := seeing()
	# Above his hearing threshold: the lid rims flash (once per time you cross it).
	var over := hearing_over()
	if over and not _noise_over:
		_rim_flash = float(_e["rimFlash"])
	_noise_over = over
	if noise_level - _last_noise >= int(_e["twitchJump"]):
		_twitch = float(_e["twitchTime"])
	_last_noise = noise_level

	var target: float
	if has_tick:
		target = float(_e["slitOpen"]) + (1.0 - float(_e["slitOpen"])) * pow(clampf(float(vis_level) / maxf(float(tick["vis"]), 1.0), 0.0, 1.0), float(_e["openCurve"])) * (1.0 if seen else float(_e["belowTickOpen"]))
	else:
		# Nobody to compare with: the eye simply mirrors how lit you are (dark crouch = a slit, torch or lamp = open).
		target = float(_e["calmDark"]) + (float(_e["calmLit"]) - float(_e["calmDark"])) * pow(vis01, float(_e["calmCurve"]))
	var follow := minf(1.0, float(_e["openSmooth"]) * step)
	_open += (target - _open) * follow
	var pulse := (float(noise_level) / 100.0) * (0.5 + 0.5 * sin(_time * float(_e["throbSpeed"])))
	var red_target := clampf(vis01 + (0.3 if seen else 0.0) + pulse * float(_e["veinsNoise"]), 0.0, 1.0)
	_redness += (red_target - _redness) * follow
	var beam := clampf(maxf(float(_src.beam), float(_e["torchBeam"]) if _src.torch_on else 0.0), 0.0, 1.0)

	var sway := roundf(sin(_time * float(_e["swaySpeed"])) * float(_e["swayPx"]))
	var jitter := 1.0 if int(floor(_time / float(_e["jitterEvery"]))) % int(_e["jitterOneIn"]) == 0 else 0.0
	var off_x := sway + jitter + (1.0 if _twitch > 0.0 else 0.0)
	var size := Vector2(float(_e["size"][0]), float(_e["size"][1]))
	_place(size, roundf(off_x * size.x / float(Draw.W)))
	var p := float(_e["pupil"]) - 1.5 * vis01
	_draw.draw({
		"open": _open, "redness": _redness, "pulse": pulse, "rim_flash": 1.0 if _rim_flash > 0.0 else 0.0, "seen": seen, "blink": _blink_now,
		"pupil": p + (float(_e["pupilBright"]) - p) * beam,
	})
	var calm := float(_e["opacityCalm"])
	_alpha = calm + (float(_e["opacitySeen"]) - calm) * (1.0 if seen else clampf(_open - float(_e["calmOpen"]), 0.0, 1.0) * 0.6)
	_rect.modulate.a = _alpha * _fade
