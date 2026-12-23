# The black patch on the cellar wall beside the travel map (#953). While friends vote about a joint raid (net_raid.gd) it says in
# chalk where to and who has answered: a tick, a cross, nothing yet. Afterwards the answers stay a moment, then a sleeve wipes them.
# It only looks at the vote (/root/Net raid) and never changes it. One quad, no collider; placed by place_setup.json "chalkBoard".
# Local space: the middle of the patch is 0, x right, y up, z out of the wall. Numbers and words: data/chalk_board.json.
extends Node3D

const Art := preload("res://scripts/chalk_art.gd")
const Hand := preload("res://scripts/chalk_hand.gd")
const GameData := preload("res://scripts/game_data.gd")
const GROUP := "chalk_board"

var written := ""               # what stands on it now, one line per row (tests read it)
var picture: Image              # the patch as it looks now
var _cfg: Dictionary
var _words: Dictionary
var _raid: Node
var _tex: ImageTexture
var _base: Image
var _pits: Image
var _question := ""
var _ask := ""
var _rows: Array = []           # [{name, answer}] as net_raid.vote_rows() gives them
var _keep := -1.0               # seconds until it is wiped

func _ready() -> void:
	add_to_group(GROUP)
	var data := GameData.load_data("chalk_board")
	_cfg = data["BOARD"]
	_words = data["WORDS"]
	_base = Hand.picture("board")
	_pits = Hand.picture("board_pits")
	var quad := QuadMesh.new()
	quad.size = Vector2(Art.BOARD) / Art.BOARD_PPM
	var mat := StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.roughness = 0.9
	mat.metallic_specular = 0.1
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	picture = _mipped(_base.duplicate())
	_tex = ImageTexture.create_from_image(picture)
	mat.albedo_texture = _tex
	var mi := MeshInstance3D.new()
	mi.name = "Patch"
	mi.mesh = quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var net := get_node_or_null("/root/Net")
	if net != null and net.raid != null:
		watch(net.raid)

func watch(raid: Node) -> void:
	_raid = raid
	raid.vote_changed.connect(_look)
	if raid.vote_open:
		_look()

static func _mipped(img: Image) -> Image:
	img.generate_mipmaps()
	return img

func _look() -> void:
	if _raid.vote_open:
		_keep = -1.0
	elif written == "":
		return
	else:
		_keep = float(_cfg["keepSeconds"])
	if _raid.get("vote_kind") == "sleep":   # the same wall asks who wants to sleep, and until when (#1038)
		show_vote(_raid.vote_place, _raid.vote_rows(), _words["sleepAsk"])
	else:
		show_vote(_raid.place_name(_raid.vote_place), _raid.vote_rows())

func show_vote(place: String, rows: Array, question := "") -> void:
	_question = question if question != "" else String(_words["ask"])
	_ask = String(_words["place"]) % place
	_rows = rows
	var img := _base.duplicate() as Image
	_write(img)
	img.blend_rect(_pits, Rect2i(Vector2i.ZERO, Art.BOARD), Vector2i.ZERO)
	picture = _mipped(img)
	_tex.update(picture)
	written = _question + " " + _ask
	for r: Dictionary in rows:
		written += "\n%s %s" % [r["name"], r["answer"]]

func wipe() -> void:
	var img := _base.duplicate() as Image
	_write(img)
	img.blend_rect(Hand.picture("board_rub"), Rect2i(Vector2i.ZERO, Art.BOARD), Vector2i.ZERO)
	picture = _mipped(img)
	_tex.update(picture)
	written = ""

func _line(img: Image, text: String, at: Dictionary, rnd_seed: int, max_x: String) -> Rect2:
	return Hand.write(img, text, Vector2(at["x"], at["y"]), rnd_seed, at["slope"], float(_cfg[max_x]) - float(at["x"]))

func _write(img: Image) -> void:
	_line(img, _question, _cfg["ask"], 1, "maxX")
	_line(img, _ask, _cfg["place"], 2, "maxX")
	for i in mini(_rows.size(), (_cfg["names"] as Array).size()):
		var at: Dictionary = _cfg["names"][i]
		var box := _line(img, _rows[i]["name"], at, 3 + i, "nameMaxX")
		if _rows[i]["answer"] == "":
			continue
		var x := maxf(box.end.x + 16.0, float(_cfg["markX"]) + float(i * 7 % 11))
		Hand.write(img, Art.YES if _rows[i]["answer"] == "yes" else Art.NO, Vector2(x, float(at["y"]) + (x - float(at["x"])) * float(at["slope"])), 11 + i * 3)

func _process(delta: float) -> void:
	if _keep >= 0.0:
		_keep -= delta
		if _keep < 0.0:
			wipe()
