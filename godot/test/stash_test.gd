# Headless test of the wardrobe that is the stash (#679: stash_panel.gd, stash_cupboard_*.gd). Unloading, burning and save+load
# of the stash are in stove_test.gd. Here:
#  - every item and every metal of the game has its own place in data/stash_view.json;
#  - open: one heap per stored kind, things and metal on their own shelves, more pieces = more drawn, never more than fit;
#  - the captions say exactly what is stored; the arrow keys reach every heap, each is on the picture, pointing finds it;
#  - Enter and a mouse click on the sack move exactly the bag's contents; Esc and E close; nothing of the paper sheet is left;
#  - E on a lit thing takes one piece into the bag (#780): saved, refused with a note when too heavy, never a metal;
#  - the baked picture is what the painter paints.
#   godot --headless --path godot -s res://test/stash_test.gd
# Prints "STASH OK ..." (exit 0) or "STASH FAIL: <reason>" (exit 1).
extends SceneTree

const Proc := preload("res://scripts/cellar_processing.gd")
const Market := preload("res://scripts/market_logic.gd")
const GameData := preload("res://scripts/game_data.gd")
const Art := preload("res://scripts/stash_cupboard_art.gd")
const Things := preload("res://scripts/stash_cupboard_things.gd")
const BAG := ["medal", "extension_cord", "extension_cord", "old_radio"]

var _frames := 0
var _place: Node
var _gs: Node
var _stash: Node
var _failed := false

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.size = Vector2i(1280, 720)  # --headless has a tiny window
	var places := root.get_node("Places")
	places.autostart = false
	places.current = "cellar"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_place = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place

func _fail(why: String) -> bool:
	if not _failed:
		print("STASH FAIL: ", why)
		quit(1)
	_failed = true
	return true

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	_stash = _place.get_node("Stash")
	for part: Callable in [_places_for_all, _empty, _heaps, _captions, _unload_by.bind(true), _unload_by.bind(false), _take, _picture]:
		part.call()
		if _failed:
			return true
	DirAccess.remove_absolute("user://save.json")
	print("STASH OK (%d heaps in the full wardrobe, %d triangles with it)" % [_n_heaps, _tris])
	quit(0)
	return true

var _n_heaps := 0
var _tris := 0

# Walks up to it at once (the real walk takes half a second).
func _open() -> void:
	_stash.open()
	_stash.view.walk._finish(1.0)
	_stash.view._process(0.1)
	_stash.cupboard._process(5.0)
	_stash.view._process(5.0)

func _shut() -> void:
	_stash.close()
	if _stash.view != null:
		_stash.view.walk._finish(0.0)
	_stash.cupboard._process(5.0)

func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	root.push_input(e)

func _places_for_all() -> void:
	var cfg: Dictionary = GameData.load_data("stash_view")["STASH_VIEW"]
	for id: String in GameData.load_data("items")["ITEMS"]:
		if not cfg["things"].has(id):
			_fail("%s has no place in the wardrobe" % id)
	for id: String in GameData.load_data("metals")["METALS"]:
		if not cfg["metals"].has(id) or not Things.new().has_method("_s_" + id):
			_fail("metal %s has no place or no model" % id)
	var old := _place.get_node_or_null("Look/wardrobe") as Node3D
	if old != null and old.visible:
		_fail("the old wardrobe still stands inside the new one")

func _empty() -> void:
	_gs.reset_state()
	_gs.state["inventory"] = []  # a new game has sausages in it (#324, sausage_test)
	_open()
	if not paused or not _stash.is_open:
		_fail("open did not pause the game")
	if _stash.cupboard.heaps.keys() != ["money"]:
		_fail("an empty wardrobe holds %s" % str(_stash.cupboard.heaps.keys()))
	if _stash.view.captions()[1] != "Szafa jest pusta." or _stash.cupboard.swing != 1.0:
		_fail("empty: %s, doors at %.2f" % [_stash.view.captions(), _stash.cupboard.swing])
	_key(KEY_ESCAPE)
	if paused or _stash.is_open:
		_fail("Esc did not close it")
	_stash.view.walk._finish(0.0)
	_stash.cupboard._process(5.0)
	if _stash.view != null or _stash.cupboard.swing != 0.0 or not _stash.cupboard.heaps.is_empty():
		_fail("after closing: doors at %.2f, %d heaps left" % [_stash.cupboard.swing, _stash.cupboard.heaps.size()])
	if root.get_camera_3d() != _place.get_node("Player/Head/Camera3D"):
		_fail("the player did not get his eyes back")
	if not (_place.get_node("Player/InteractHud") as CanvasLayer).visible:
		_fail("the prompt did not come back")

	_stash.open()
	_stash.close()  # before the first step
	if paused or _stash.view != null or not (_place.get_node("Player/InteractHud") as CanvasLayer).visible:
		_fail("shutting it at once leaves the view hanging")
	_stash.open()
	_stash.view.walk._finish(1.0)
	_stash.close()
	_stash.open()  # again while still stepping back
	if not paused or not _stash.is_open or not root.get_camera_3d().get_parent() == _stash.cupboard:
		_fail("it does not open again while stepping back")
	_shut()

func _heaps() -> void:
	_gs.reset_state()
	_gs.state["inventory"] = []
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	var metals: Dictionary = GameData.load_data("metals")["METALS"]
	var few := {}
	for many: int in [1, 40]:
		for id: String in items:
			_gs.add_item(id, many)
		for id: String in metals:
			_gs.add_metal(id, 0.001 if many == 1 else 50.0)
		_open()
		var heaps: Dictionary = _stash.cupboard.heaps
		if heaps.size() != items.size() + metals.size() + 1:
			_fail("%d heaps for %d kinds" % [heaps.size(), items.size() + metals.size()])
			return
		for id: String in heaps:
			var h: Dictionary = heaps[id]
			if id != "money" and h["layer"] != ("metal" if metals.has(id) else "thing"):
				_fail("%s lies among the wrong things" % id)
			if many == 1:
				few[id] = h["drawn"]
				if h["drawn"] != 1 and id != "money":
					_fail("one %s is drawn as %d" % [id, h["drawn"]])
			elif id != "money" and h["drawn"] <= few[id]:
				_fail("40 more of %s look the same" % id)
			var at: Vector3 = h["at"]
			if absf(at.x) > 0.95 or at.y < 0.1 or at.y > 2.1 or at.z < -0.56 or at.z > 0.5:
				_fail("%s lies at %s, outside the wardrobe" % [id, at])
		if many == 40:
			_n_heaps = heaps.size()
			for m: MeshInstance3D in _stash.cupboard.find_children("*", "MeshInstance3D", true, false):
				_tris += m.mesh.get_faces().size() / 3
			_reach()
		_shut()

# The arrow keys visit every heap; each is on the picture when it is chosen, and the mouse finds one there.
func _reach() -> void:
	var view: Node = _stash.view
	var frame := root.get_visible_rect()
	var seen := {}
	for i in _n_heaps:
		_key(KEY_RIGHT)
		for k in 30:
			view._process(0.1)
		var id: String = view.walk.focused
		seen[id] = true
		var p: Vector2 = view.walk.on_picture(id)
		if not frame.has_point(p):
			_fail("%s is off the picture at %s" % [id, p])
		if view.walk.pick_at(p) == "":
			_fail("pointing at %s finds nothing" % id)
	if seen.size() != _n_heaps:
		_fail("the arrow keys reach %d of %d heaps" % [seen.size(), _n_heaps])

func _captions() -> void:
	_gs.reset_state()
	_gs.state["inventory"] = []
	_gs.add_item("extension_cord", 7)
	_gs.add_item("medal", 2)
	_gs.add_metal("copper_burnt", 2.345)
	_gs.add_metal("lead", 1.5)
	_gs.state["money"] = 1234
	_open()
	var view: Node = _stash.view
	var sum := "Rzeczy: %s kg\nMetal: %s kg" % [Proc.kg_text(Proc.stash_weight(_gs)), Proc.kg_text(3.845)]
	var want := {"extension_cord": ["Przedłużacz", "7 szt. · 10.5 kg\nE: do torby"], "medal": ["Medal za pracę", "2 szt. · 0.1 kg\nE: do torby"],
		"copper_burnt": ["Miedź opalona", "%s kg · metal do sprzedania" % Proc.kg_text(2.345)], "lead": ["Ołów", "1.5 kg · metal do sprzedania"], "money": ["Pieniądze", "1 234 rub."]}
	for id: String in want:
		view.choose(id)
		var c: Array = view.captions()
		if c != [want[id][0], want[id][1], sum] or view._name.text != c[0] or view._about.text != c[1] or view._sum.text != c[2]:
			_fail("caption of %s: %s" % [id, c])
	# grams of a per-gram metal stay readable (#865), ordinary metal stays in kilos
	if Proc.amount_text("platinum", 0.0008) != "0,8 g" or Proc.amount_text("steel", 12.0) != "12 kg" or Market.format_need("platinum", 0.0008) != "0,8 g":
		_fail("amounts read %s / %s / %s" % [Proc.amount_text("platinum", 0.0008), Proc.amount_text("steel", 12.0), Market.format_need("platinum", 0.0008)])
	if sum != "Rzeczy: 10.6 kg\nMetal: 3.85 kg":
		_fail("the sums are wrong: %s" % sum)
	# Nothing of the paper sheet: only our three labels, all in the game's own font
	for l: Label in _stash.find_children("*", "Label", true, false):
		if not (l.get_theme_font("font") is FontFile):
			_fail("a label in a system font: %s" % l.text)
	for n: Node in _stash.find_children("*", "Control", true, false):
		if not (n is Label):
			_fail("a sheet is still there: %s" % n)
	_shut()

func _unload_by(key: bool) -> void:
	_gs.reset_state()
	_gs.state["inventory"] = []
	_gs.add_item("extension_cord", 1)
	for id: String in BAG:
		_gs.bag_add(id)
	var kg: float = _gs.bag_weight() + Proc.stash_weight(_gs)
	_open()
	var view: Node = _stash.view
	if not _stash.cupboard.heaps.has("bag"):
		_fail("no sack by the wardrobe")
		return
	if key:
		view.choose("bag")
		_key(KEY_ENTER)
	else:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = view.walk.on_picture("bag")
		root.push_input(click)
	var how := "Enter" if key else "a click"
	if not (_gs.state["bag"] as Array).is_empty() or _stash.cupboard.heaps.has("bag"):
		_fail("%s on the sack did not empty it" % how)
	if _gs.count_item("extension_cord") != 3 or _gs.count_item("medal") != 1 or _gs.count_item("old_radio") != 1 or (_gs.state["inventory"] as Array).size() != 3:
		_fail("%s: stored %s" % [how, _gs.state["inventory"]])
	if absf(Proc.stash_weight(_gs) - kg) > 1e-6 or not view.captions()[2].begins_with("Rzeczy: %s kg" % Proc.kg_text(kg)):
		_fail("%s: %.2f kg went in, %s" % [how, kg, view.captions()])
	if _stash.cupboard.heaps["extension_cord"]["drawn"] != 3 or not _stash.cupboard.heaps.has("old_radio"):
		_fail("%s: the shelves do not show it" % how)
	_key(KEY_E)
	if paused or _stash.is_open:
		_fail("E did not close it")
	_stash.view.walk._finish(0.0)
	_stash.cupboard._process(5.0)

func _take() -> void:
	_gs.reset_state()  # a new game: two sausages in the wardrobe
	_gs.add_metal("lead", 1.5)
	_open()
	var view: Node = _stash.view
	view.choose("sausage")
	_key(KEY_E)
	if not _stash.is_open or _gs.count_item("sausage") != 1 or _gs.state["bag"] != ["sausage"]:
		_fail("E on the sausage: stash %d, bag %s, open %s" % [_gs.count_item("sausage"), _gs.state["bag"], _stash.is_open])
		return
	if view.walk.focused != "sausage" or _stash.cupboard.heaps["sausage"]["drawn"] != 1 or not _stash.cupboard.heaps.has("bag"):
		_fail("after taking: lit %s, heaps %s" % [view.walk.focused, _stash.cupboard.heaps.keys()])
	_gs.reset_state()
	if not _gs.load_game() or _gs.count_item("sausage") != 1 or _gs.state["bag"] != ["sausage"]:
		_fail("save and load: stash %d, bag %s" % [_gs.count_item("sausage"), _gs.state["bag"]])

	while _gs.bag_fits("sausage"):
		_gs.bag_add("stone")
		if not _gs.bag_fits("stone"):
			break
	while _gs.bag_fits("sausage"):
		_gs.bag_add("sausage")
	var bag: Array = (_gs.state["bag"] as Array).duplicate()
	view.choose("sausage")
	_key(KEY_E)
	var note: String = view.captions()[1]
	if _gs.count_item("sausage") != 1 or _gs.state["bag"] != bag or not note.begins_with("Za ciężko: torba"):
		_fail("full bag: stash %d, note '%s'" % [_gs.count_item("sausage"), note])
	print("full bag note: ", note)

	view.choose("bag")  # put back: the sack
	_gs.state["bag"] = ["sausage"]
	_key(KEY_E)
	if _gs.count_item("sausage") != 2 or not (_gs.state["bag"] as Array).is_empty() or not _stash.is_open:
		_fail("put back: stash %d, bag %s" % [_gs.count_item("sausage"), _gs.state["bag"]])

	if _gs.can_take("lead") or _gs.stash_to_bag("lead") or _stash.use("lead"):
		_fail("a metal can be taken")
	view.choose("lead")
	_key(KEY_E)  # nothing to take: E closes as before
	if _stash.is_open or float(_gs.state["metals"]["lead"]) != 1.5 or not (_gs.state["bag"] as Array).is_empty():
		_fail("E on a metal: open %s, bag %s" % [_stash.is_open, _gs.state["bag"]])
	_shut()

func _picture() -> void:
	var baked := Image.load_from_file(ProjectSettings.globalize_path(Art.PATH))
	var fresh: Image = Art.paint()
	if baked == null or baked.get_size() != fresh.get_size():
		_fail("cupboard.png is missing or another size: run tools/bake_stash_cupboard.gd")
		return
	baked.convert(Image.FORMAT_RGBA8)
	if baked.compute_image_metrics(fresh, false)["mean"] > 1.0:
		_fail("cupboard.png is not what the painter paints: run tools/bake_stash_cupboard.gd")
