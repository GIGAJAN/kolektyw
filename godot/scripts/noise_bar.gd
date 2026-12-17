# The sneaking noise bar (#545): ONE thin bar under the eye that is there only while you are crouched (you are sneaking: this is when
# a number helps). It shows how loud you are right now (1..100, the number sits on the bar) and where the ears of whoever matters
# would just hear you:
#   a pale tick  = the nearest guard's hearing threshold (his tick on the eye, StealthEye.tick["noise"]),
#   a brown tick with a notch = the nearest guard's DOG's hearing threshold (dog_brain.gd tells it every sniff: set_dog),
#   a little dog next to the bar, shown only while a dog is near: lit when its nose has you (smell), blinking with raised ears when it
#   hears you. When the dog has no eyes in this game, "sees you" is its nose: scent finds you where a torch and a wall do not matter.
# The bar goes red where your noise reaches a tick, so you can play it without reading the number. Standing or running, it fades out
# in 0.2 s (the eye is enough then: the stealth is not about the quiet any more).
# Own CanvasLayer above the retro pass (like stealth_eye.gd, which it reads); the Menu hides it with the group "center_dot".
# Look: scuffed and worn (a dark panel, a plank edge with chips, a concrete fill with a ragged end), colours only from palette.gd.
# Numbers: NOISE_BAR in data/stealth.json. The player makes it (player.gd) as a child named "NoiseBar"; dogs find it by that name.
extends CanvasLayer

const GameData := preload("res://scripts/game_data.gd")
const Sense := preload("res://scripts/stealth_sense.gd")
const PaletteScript := preload("res://scripts/palette.gd")

var shown := 0.0           # 0..1: how much the bar is faded in (0 = gone), eased over NOISE_BAR.fade seconds
var level := 1             # the noise level on the bar, 1..100
var guard_tick := -1.0     # the nearest guard's threshold (noise level) or -1
var dog_tick := -1.0       # the nearest dog's threshold (noise level) or -1
var dog_smells := false    # a dog's nose has you right now
var dog_hears := false     # a dog's ears have you right now

var _n: Dictionary
var _src: Node             # player_stealth.gd: .noise .stance
var _canvas: Control
var _off := false          # a place with no stealth (the cellar): no bar
var _dogs := {}            # dog instance id -> {dist, noise, smell, hear, stamp (ms)}
var _time := 0.0
var _shown_level := 1.0
var _font: Font

func setup(source: Node) -> void:
	_src = source

func _ready() -> void:
	layer = 2
	_n = GameData.load_data("stealth")["NOISE_BAR"]
	_font = SystemFont.new()
	(_font as SystemFont).font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_CENTER)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_paint)
	add_child(_canvas)
	_canvas.visible = false
	add_to_group("center_dot")  # Menu hides it while open and calls refresh() when it closes
	call_deferred("_check_place")

# The cellar and the courtyard are not raids: nobody listens there.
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

## A dog asks before it does any work for the bar: only while you sneak (the bar is there).
func wants_dog() -> bool:
	return not _off and _sneaking()

## A dog (by its instance id) says where its ears are: {noise: the level at which it would just hear you from where it stands
## (101 = out of reach), smell: its nose has you, hear: its ears have you}; dist = metres to it. The nearest dog wins.
func set_dog(id: int, dist: float, data: Dictionary) -> void:
	var d := data.duplicate()
	d["dist"] = dist
	d["stamp"] = Time.get_ticks_msec()
	_dogs[id] = d
	_pick_dog()

## A dog that is out of range (or gone) takes itself off the bar.
func clear_dog(id: int) -> void:
	if _dogs.erase(id):
		_pick_dog()

# The nearest dog that spoke lately decides the tick and the little dog.
func _pick_dog() -> void:
	var now := Time.get_ticks_msec()
	var near := INF
	var best: Dictionary = {}
	for id in _dogs.keys():
		var d: Dictionary = _dogs[id]
		if float(now - int(d["stamp"])) / 1000.0 > float(_n["dogStale"]):
			_dogs.erase(id)   # it stopped telling us (freed, or you stopped sneaking for a while)
			continue
		if float(d["dist"]) < near:
			near = float(d["dist"])
			best = d
	if best.is_empty():
		dog_tick = -1.0
		dog_smells = false
		dog_hears = false
		return
	var need := float(best["noise"])
	dog_tick = need if need <= 100.0 else -1.0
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

func _sneaking() -> bool:
	return _src != null and String(_src.get("stance")) == "crouch"

func _process(delta: float) -> void:
	if not visible or _src == null:
		return
	_time += delta
	var target := 1.0 if _sneaking() else 0.0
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
		guard_tick = float((t as Dictionary)["noise"]) if t is Dictionary and (t as Dictionary).has("noise") and float((t as Dictionary)["noise"]) <= 100.0 else -1.0
	level = lvl
	_shown_level += (float(lvl) - _shown_level) * minf(1.0, float(_n["smooth"]) * delta)
	_canvas.modulate.a = shown
	_canvas.queue_redraw()

## The colour of the fill: concrete, and warning red where your noise reaches a tick.
func over_a_tick() -> bool:
	return (guard_tick > 0.0 and float(level) >= guard_tick) or (dog_tick > 0.0 and float(level) >= dog_tick)

# ---- drawing ---------------------------------------------------------------------------------------------------------

# A small deterministic wobble (0..1) so the edges look chipped, but never flicker.
func _wob(i: int) -> float:
	return float((i * 7919 + 104729) % 13) / 12.0

func _paint() -> void:
	var size := Vector2(float(_n["size"][0]), float(_n["size"][1]))
	var origin := Vector2(-size.x / 2.0 - 16.0, float(_n["below"]))   # a little left of centre: the dog sits on the right
	var panel := Rect2(origin, size)
	var c := _canvas
	# panel and plank edge, the edge broken into chipped pieces
	c.draw_rect(panel, PaletteScript.STEEL_DARK)
	var seg := 8
	var w := size.x / float(seg)
	for i in seg:
		var chip := 1.0 + floorf(_wob(i) * 2.0)
		c.draw_rect(Rect2(origin.x + w * i, origin.y - 1.0, w, chip), PaletteScript.WOOD)
		c.draw_rect(Rect2(origin.x + w * i, origin.y + size.y - chip + 1.0, w, chip), PaletteScript.WOOD)
	c.draw_rect(Rect2(origin.x - 1.0, origin.y, 2.0, size.y), PaletteScript.WOOD)
	c.draw_rect(Rect2(origin.x + size.x - 1.0, origin.y + 1.0, 2.0, size.y - 2.0), PaletteScript.WOOD)
	# the fill, with a ragged end
	var frac := clampf(_shown_level / 100.0, 0.0, 1.0)
	var inner := Rect2(origin + Vector2(2.0, 2.0), size - Vector2(4.0, 4.0))
	var fill_w := inner.size.x * frac
	var col := PaletteScript.WARNING_RED if over_a_tick() else PaletteScript.CONCRETE
	c.draw_rect(Rect2(inner.position, Vector2(fill_w, inner.size.y)), col)
	for j in int(inner.size.y / 2.0):
		var jag := (_wob(j) - 0.5) * 3.0
		c.draw_rect(Rect2(inner.position.x + fill_w - 1.0 + jag, inner.position.y + j * 2.0, 2.0, 2.0), col if jag < 0.0 else PaletteScript.STEEL_DARK)
	# scratches over the fill (worn, not glossy)
	for k in 3:
		var sx := inner.position.x + inner.size.x * (0.2 + 0.3 * k)
		c.draw_line(Vector2(sx, inner.position.y), Vector2(sx + 3.0, inner.position.y + inner.size.y), Color(PaletteScript.STEEL_DARK, 0.35), 1.0)
	# the ticks: the guard's (pale, full height), the dog's (brown with a notch on top)
	if guard_tick > 0.0:
		var gx := inner.position.x + inner.size.x * clampf(guard_tick / 100.0, 0.0, 1.0)
		c.draw_rect(Rect2(gx - 1.0, origin.y - 3.0, float(_n["tickWidth"]), size.y + 6.0), PaletteScript.TEXT_PAPER)
	if dog_tick > 0.0:
		var dx := inner.position.x + inner.size.x * clampf(dog_tick / 100.0, 0.0, 1.0)
		c.draw_rect(Rect2(dx - 1.0, origin.y - 2.0, float(_n["tickWidth"]), size.y + 4.0), PaletteScript.DOG_MUZZLE)
		c.draw_rect(Rect2(dx - 3.0, origin.y - 6.0, 6.0, 3.0), PaletteScript.DOG_MUZZLE)
	# the number, on the bar
	var txt := str(level)
	var fs := int(_n["fontSize"])
	var tp := Vector2(origin.x + 6.0, origin.y + size.y - 3.0)
	c.draw_string_outline(_font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, PaletteScript.PANEL_DARK)
	c.draw_string(_font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, PaletteScript.TEXT_PAPER)
	_paint_dog(Vector2(origin.x + size.x + 8.0 + 5.0 * float(_n["dogUnit"]), origin.y + size.y / 2.0))

# The little dog (flat boxes, side view, nose to the right): dim when nothing is found, bright with scent wisps when its nose has you,
# blinking with an ear arc when its ears have you.
func _paint_dog(at: Vector2) -> void:
	var st := dog_state()
	if st == "none":
		return
	var blink := int(floor(_time * float(_n["blinkHz"]) * 2.0)) % 2 == 0
	var lit := st == "smell" or st == "both" or (st == "hear" and blink)
	var coat := PaletteScript.DOG_MUZZLE if lit else Color(PaletteScript.DOG_COAT, 0.55)
	var c := _canvas
	var u := float(_n["dogUnit"])
	var p := at + Vector2(-5.0 * u, -3.0 * u)
	c.draw_rect(Rect2(p, Vector2(8.0 * u, 3.0 * u)), coat)                                          # body
	c.draw_rect(Rect2(p + Vector2(7.0 * u, -2.0 * u), Vector2(3.5 * u, 3.0 * u)), coat)               # head
	c.draw_rect(Rect2(p + Vector2(10.5 * u, -0.5 * u), Vector2(1.5 * u, 1.5 * u)), PaletteScript.DOG_COAT if lit else coat)   # nose
	c.draw_rect(Rect2(p + Vector2(7.5 * u, -4.0 * u), Vector2(1.2 * u, 2.2 * u)), coat)               # ear
	c.draw_rect(Rect2(p + Vector2(0.0, 3.0 * u), Vector2(1.2 * u, 2.5 * u)), coat)                    # legs
	c.draw_rect(Rect2(p + Vector2(6.0 * u, 3.0 * u), Vector2(1.2 * u, 2.5 * u)), coat)
	c.draw_rect(Rect2(p + Vector2(-2.0 * u, -1.0 * u), Vector2(2.5 * u, 1.0 * u)), coat)              # tail
	if dog_smells:   # scent wisps in front of the nose
		for i in 2:
			var y := p.y + (0.5 + 1.8 * float(i)) * u
			c.draw_line(Vector2(p.x + 12.5 * u, y), Vector2(p.x + 14.5 * u, y - 1.0 * u), PaletteScript.TEXT_PAPER, 1.0)
	if dog_hears and blink:   # sound arcs above the ear
		c.draw_arc(Vector2(p.x + 8.0 * u, p.y - 3.0 * u), 3.5 * u, -PI * 0.9, -PI * 0.1, 6, PaletteScript.TEXT_PAPER, 1.0)
