# Contact sheet of the flat wear-layer base textures with labels -> docs/img/layers_bases_flat.png (#481). Headless, no renderer.
#   godot --headless --path godot -s res://tools/layers_contact_sheet.gd
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
# 3x5 pixel font, row-major bits; only A-Z and _ are needed for texture names.
const GLYPHS := {
	"A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110", "E": "111100110100111",
	"F": "111100110100100", "G": "011100101101011", "H": "101101111101101", "I": "111010010010111", "J": "001001001101010",
	"K": "101101110101101", "L": "100100100100111", "M": "101111111101101", "N": "110101101101101", "O": "010101101101010",
	"P": "110101110100100", "Q": "010101101111011", "R": "110101110101101", "S": "011100010001110", "T": "111010010010010",
	"U": "101101101101111", "V": "101101101101010", "W": "101101111111101", "X": "101101010101101", "Y": "101101010010010",
	"Z": "111001010100111", "_": "000000000000111",
}
const COLS := 4
const GAP := 10
const LABEL_H := 24

func _initialize() -> void:
	var cfg := GameData.load_data("wear_layers")
	var names: Array = (cfg["textures"] as Dictionary).keys()
	var cell := 256
	var rows := (names.size() + COLS - 1) / COLS
	var sheet := Image.create(COLS * (cell + GAP) + GAP, rows * (cell + LABEL_H + GAP) + GAP, false, Image.FORMAT_RGB8)
	sheet.fill(Color.BLACK)
	for i in names.size():
		var img := LayerBases.bake(names[i], cfg["textures"][names[i]])
		var ox := GAP + (i % COLS) * (cell + GAP)
		var oy := GAP + (i / COLS) * (cell + LABEL_H + GAP)
		sheet.blit_rect(img, Rect2i(0, 0, cell, cell), Vector2i(ox, oy + LABEL_H))
		_text(sheet, String(names[i]).to_upper(), ox, oy + 4)
	sheet.save_png(ProjectSettings.globalize_path("res://../docs/img/layers_bases_flat.png"))
	print("CONTACT_SHEET OK ", names.size())
	quit()

func _text(img: Image, t: String, x: int, y: int) -> void:
	for ch in t:
		if GLYPHS.has(ch):
			var g: String = GLYPHS[ch]
			for k in 15:
				if g[k] == "1":
					img.fill_rect(Rect2i(x + (k % 3) * 3, y + (k / 3) * 3, 3, 3), Color.WHITE)
		x += 12
