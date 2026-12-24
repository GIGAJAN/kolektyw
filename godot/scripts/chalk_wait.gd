# The wall you wait at when your raid is over and your friends are still in there (#954, net_raid.gd): bricks at night fill the
# picture, the friends' names stand on them in chalk. Still inside = plain; back at the car = ringed; caught = struck through; the
# two other ends get only their word. The time they have left is in chalk too, and the HUD's letters say when you all go home.
# No input. Laid out round the middle in pixels of the small picture (hud_pixel.gd); numbers and words: data/chalk_board.json WAIT.
extends "res://scripts/hud_pixel.gd"

const Art := preload("res://scripts/chalk_art.gd")
const Hand := preload("res://scripts/chalk_hand.gd")

var written := ""          # what stands on the wall, one line per row (tests read it)
var shown: Image           # the wall as it looks now
var _cfg: Dictionary
var _words: Dictionary     # what is written beside a name for each state
var _view: TextureRect
var _home: Label
var _tex: ImageTexture
var _names: Image          # the wall with everything but the time; only that is written anew each second
var _names_of := ""
var _wide := 0

func _init() -> void:
	_cfg = GameData.load_data("chalk_board")["WAIT"]
	_words = GameData.load_data("chalk_board")["WORDS"]

func _ready() -> void:
	_view = TextureRect.new()
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_view)
	move_child(_view, 0)
	_home = words(Palette.TEXT_PAPER)
	_lay_out()

# `friends` = [{name, state}], state as in net_raid.raid_states; `clock` = "3:12".
func say(title: String, friends: Array, clock: String, home: String) -> void:
	var now := title
	for f: Dictionary in friends:
		now += "\n%s %s" % [f["name"], f["state"]]
	var fits := mini(pic.x, Art.WALL.x)
	if now != _names_of or fits != _wide:
		_names_of = now
		_wide = fits
		_names = Hand.picture("wall")
		_write_names(title, friends)
		_names.blend_rect(Hand.picture("wall_pits"), Rect2i(Vector2i.ZERO, Art.WALL), Vector2i.ZERO)
	elif written == now + "\n" + clock:
		return
	written = now + "\n" + clock
	var img := _names.duplicate() as Image
	var at: Dictionary = _cfg["clock"]
	# Over the pits: the time is gone over again and again, so it is pressed into them and can be read at a glance
	Hand.write(img, String(_cfg["left"]) % clock, _spot(at), 40, at["slope"], _room(at))
	shown = img
	if _tex == null:
		_tex = ImageTexture.create_from_image(img)
		_view.texture = _tex
	else:
		_tex.update(img)
	_home.text = home
	_lay_out()

# Places are given from the middle of the picture, drawn for one 640 wide; a narrower one pulls them together.
func _spot(at: Dictionary) -> Vector2:
	return Vector2(Art.WALL) * 0.5 + Vector2(float(at["x"]) * minf(1.0, _wide / 640.0), at["y"])

# How far a line may go before it leaves the narrowest picture.
func _room(at: Dictionary) -> float:
	return Art.WALL.x * 0.5 + minf(_wide, 640.0) * 0.5 - 24.0 - _spot(at).x

func _write_names(title: String, friends: Array) -> void:
	var top: Dictionary = _cfg["title"]
	Hand.write(_names, title, _spot(top), 31, top["slope"], _room(top))
	var rows: Array = _cfg["names"]
	for i in mini(friends.size(), rows.size()):
		var at: Dictionary = rows[i]
		var state := String(friends[i]["state"])
		var name_room := float(_cfg["nameWidth"]) * minf(1.0, _wide / 640.0)
		var box := Hand.write(_names, friends[i]["name"], _spot(at), 33 + i, at["slope"], name_room)
		if state == "clean":
			_ring(box, 50 + i)
		elif state == "caught":
			_strike(box, 60 + i)
		var word := String(_words.get(state, ""))
		if word != "":
			var side := {"x": (box.end.x + float(_cfg["wordGap"]) - Art.WALL.x * 0.5) / minf(1.0, _wide / 640.0), "y": float(at["y"]) + 5.0 - i * 3.0}
			Hand.write(_names, word, _spot(side), 36 + i, -float(at["slope"]), _room(side))

# Two quick turns of the hand round a name; the ends miss each other.
func _ring(box: Rect2, rnd_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = rnd_seed
	var o := box.get_center() + Vector2(0, 1)
	var r := box.size * 0.5 + Vector2(20, 13)
	var line := PackedVector2Array()
	var start := rng.randf_range(-2.4, -1.9)
	for k in 47:
		var a := start + k * TAU / 27.0
		var grow := 1.0 + 0.05 * sin(k * 0.55) - 0.0016 * k
		# flatter than an ellipse at the long sides, as one draws round a word
		var c := Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.72), signf(sin(a)) * pow(absf(sin(a)), 0.8))
		line.append(o + c * r * grow + Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8)))
	Art.stroke(_names, line, 4.6, rng, Art.tooth(rnd_seed), 0.92)

# One hard line through it and a second one back.
func _strike(box: Rect2, rnd_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = rnd_seed
	var y := box.get_center().y
	var line := PackedVector2Array([Vector2(box.position.x - 13, y + 5), Vector2(box.get_center().x, y - 1), Vector2(box.end.x + 15, y - 5),
		Vector2(box.end.x + 9, y - 1), Vector2(box.get_center().x, y + 6), Vector2(box.get_center().x - 40, y + 9)])
	Art.stroke(_names, line, 4.6, rng, Art.tooth(rnd_seed), 1.05)

func _lay_out() -> void:
	if _view == null:
		return
	# Whole pixels wherever the wall is big enough (nearly always); a huge picture stretches it.
	var k := maxf(1.0, maxf(float(pic.x) / Art.WALL.x, float(pic.y) / Art.WALL.y))
	_view.size = Vector2(Art.WALL) * k
	_view.position = ((Vector2(pic) - _view.size) * 0.5).floor()
	put(_home, _home.text, pic.x * 0.5, pic.y - float(_cfg["homeUp"]), 0, true)
