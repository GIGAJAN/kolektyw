# Hall props texture atlas (#499): one picture, every object kind has its own drawn regions (PS1 style).
# Layout and colour names live in data/obj_sheets.json; the drawing is in obj_sheets_draw.gd. Deterministic:
# same seed, same pixels. Picture rule for every region: top of the region = top of the object face, bottom = floor,
# u runs left to right along the face. Baked by tools/bake_obj_sheets.gd, checked by test/obj_sheets_test.gd.
class_name ObjSheets
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const PNG_PATH := "res://materials/obj/hall_props.png"

static func config() -> Dictionary:
	return GameData.load_data("obj_sheets")

static func rect_of(e: Dictionary) -> Rect2i:
	var r: Array = e["rect"]
	return Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))

# Stable per-region seed (String.hash is stable across runs).
static func region_seed(cfg: Dictionary, name: String) -> int:
	return int(cfg["seed"]) + int(name.hash() % 100000)

static func colours_of(e: Dictionary) -> Array[Color]:
	var map: Dictionary = (load("res://scripts/palette.gd") as Script).get_script_constant_map()
	var out: Array[Color] = []
	for n in e["colours"]:
		out.append(map[n])
	return out

static func paint_region(cfg: Dictionary, name: String) -> Image:
	var e: Dictionary = cfg["regions"][name]
	var r := rect_of(e)
	var img := Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
	ObjSheetsDraw.draw(String(e["draw"]), img, colours_of(e), region_seed(cfg, name), e)
	return img

static func paint(cfg: Dictionary) -> Image:
	var size := int(cfg["size"])
	var atlas := Image.create(size, size, false, Image.FORMAT_RGBA8)
	atlas.fill(Palette.COAL)  # unused corners read as dark soot, not as a hole
	for name in cfg["regions"]:
		var img := paint_region(cfg, name)
		atlas.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), rect_of(cfg["regions"][name]).position)
	return atlas

static func luminance_std(img: Image) -> float:
	var s := 0.0
	var s2 := 0.0
	var n := img.get_width() * img.get_height()
	for y in img.get_height():
		for x in img.get_width():
			var l := img.get_pixel(x, y).get_luminance()
			s += l
			s2 += l * l
	var m := s / n
	return sqrt(maxf(s2 / n - m * m, 0.0))
