# The frame of scattered scrap and supper things round the loading picture (#1172). Pieces:
# materials/loading/frame_*.png, painted by tools/bake_loading_frame.py. The rows along the edges are longer than any
# normal window: laid from the middle outwards, cut off by the window and covered by the heaps in the corners, so nothing
# is ever stretched or repeated.
extends Control

const DIR := "res://materials/loading/frame_%s.png"
const PICTURE := Vector2(576, 432)   # the smallest picture (4:3) the frame is drawn for, in its own pixels
const REACH := 23.0                  # how far in the bottom row comes, in the same pixels: words stay out of there

var _piece := {}

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	clip_contents = true
	set_anchors_preset(PRESET_FULL_RECT)
	for id: String in ["top", "bottom", "left", "right", "tl", "tr", "bl", "br"]:
		_piece[id] = load(DIR % id)

# Screen pixels per frame pixel. Very wide or tall windows get a bigger one, so that the bars still reach the corners.
func unit(win: Vector2) -> float:
	var u := minf(win.y / PICTURE.y, win.x / PICTURE.x)
	return maxf(u, maxf(win.x / _piece["top"].get_width(), win.y / _piece["left"].get_height()))

# How much of the window's edge the frame takes, in screen pixels.
func reach(win: Vector2) -> float:
	return REACH * unit(win)

func _draw() -> void:
	if size.x < 2.0 or size.y < 2.0:
		return
	var u := unit(size)
	var s := (size / u).ceil()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(u, u))
	var side_y := floorf((s.y - _piece["left"].get_height()) * 0.5)
	var bar_x := floorf((s.x - _piece["top"].get_width()) * 0.5)
	_put("left", 0, side_y)
	_put("right", s.x - _piece["right"].get_width(), side_y)
	_put("top", bar_x, 0)
	_put("bottom", bar_x, s.y - _piece["bottom"].get_height())
	_put("tl", 0, 0)
	_put("tr", s.x - _piece["tr"].get_width(), 0)
	_put("bl", 0, s.y - _piece["bl"].get_height())
	_put("br", s.x - _piece["br"].get_width(), s.y - _piece["br"].get_height())

func _put(id: String, x: float, y: float) -> void:
	draw_texture(_piece[id], Vector2(x, y))
