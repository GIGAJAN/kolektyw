# The words of the finale (#867): plain lines in the game's own pixel letters on the sky, one after another, no paper and no box.
# A full page stays a moment, then the next begins. Also the black of the fade and the small hint that Esc skips.
# What is written: data/credits.json (as on the title board) and data/ending.json "credits".
extends "res://scripts/hud_pixel.gd"

var said: PackedStringArray = []  # every line that has come up (for the test)

var _black: ColorRect
var _hint: Label
var _lines: Array[Label] = []
var _pages: Array = []   # [[text, heading], ...] each
var _times: Array = []   # [second, page, how many lines of it show]
var _shown := Vector2i(-1, 0)

func _ready() -> void:
	layer = 45
	_black = ColorRect.new()
	_black.color = Color(Palette.NEAR_BLACK, 0.0)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)
	_hint = words(Palette.PAPER)
	_hint.visible = false
	_lay_out()

# `entries` = credits.json CREDITS, `cfg` = ending.json "credits", `seconds` = how long the whole of it may take.
func plan(entries: Array, cfg: Dictionary, seconds: float) -> void:
	_pages = [[]]
	for e: Dictionary in entries:
		if e.has("gap"):
			if not (_pages.back() as Array).is_empty():
				_pages.append([])
			continue
		var text := ""
		for k: String in ["big", "head", "line", "small"]:
			if e.has(k):
				text = String(e[k])
		(_pages.back() as Array).append([text, e.has("big") or e.has("head")])
		if e.get("head", "") == cfg["namesUnder"]:
			for n: String in cfg["names"]:
				(_pages.back() as Array).append([n, false])
	while (_pages.back() as Array).is_empty():
		_pages.pop_back()
	_pages.pop_back()  # the board's closing line is the courtyard's guard; the plots have none
	_pages.append([[String(cfg["last"]), false]])
	var count := 0
	for p: Array in _pages:
		count += p.size()
	var hold := float(cfg["hold"])
	var every := maxf(0.2, (seconds - hold * _pages.size()) / count)
	var t := 0.0
	_times = []
	for i in _pages.size():
		for k in (_pages[i] as Array).size():
			_times.append([t, i, k + 1])
			t += every
		t += hold

# t = seconds since the first line; below 0: nothing.
func show_at(t: float) -> void:
	var now := Vector2i(-1, 0)
	for e: Array in _times:
		if t >= float(e[0]):
			now = Vector2i(e[1], e[2])
	if now == _shown:
		return
	_shown = now
	if now.x >= 0:
		var text := String(_pages[now.x][now.y - 1][0])
		if not said.has(text):
			said.append(text)
	_write()

func clear() -> void:
	show_at(-1.0)

func black(alpha: float) -> void:
	_black.color.a = alpha

func hint(text: String) -> void:
	_hint.visible = text != ""
	if _hint.visible:
		put(_hint, text, pic.x * 0.5, pic.y - 24, 0)

func _write() -> void:
	for l in _lines:
		l.queue_free()
	_lines.clear()
	if _shown.x < 0:
		return
	var page: Array = _pages[_shown.x]
	var made: Array[Label] = []
	var tall := 0.0
	for i in page.size():  # the whole page is measured, so lines do not jump as the next one comes
		var l := words(Palette.TEXT_PAPER if page[i][1] else Palette.PAPER, page[i][1])
		put(l, String(page[i][0]), pic.x * 0.5, 0, 0, true)
		made.append(l)
		tall += l.size.y + 6.0
	var y := (pic.y - tall) * 0.45
	for i in page.size():
		made[i].position.y = floorf(y)
		made[i].visible = i < _shown.y
		y += made[i].size.y + 6.0
	_lines = made

func _lay_out() -> void:
	if _black == null:
		return
	_black.size = Vector2(pic)
	if _hint.visible:
		put(_hint, _hint.text, pic.x * 0.5, pic.y - 24, 0)
	if _shown.x >= 0:
		_write()
