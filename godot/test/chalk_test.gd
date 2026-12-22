# Headless test of writing in chalk (#953): the baked pictures are a fresh bake in at most 24 palette colours, no letter is cut by
# its cell, every Polish letter has its own drawing and an unknown one a scribble, the longest names stay on the patch, and in the
# cellar the patch shows a vote (answers as they come, a cross, then a wipe) and leaves everything else alone.
#   godot --headless --path godot -s res://test/chalk_test.gd
# Prints "CHALK OK" (exit 0) or "CHALK FAIL: <reason>" (exit 1).
extends SceneTree

const Art := preload("res://scripts/chalk_art.gd")
const Hand := preload("res://scripts/chalk_hand.gd")

class Vote extends Node:
	signal vote_changed
	var vote_open := false
	var vote_place := "depot"
	var rows := []
	func vote_rows() -> Array:
		return rows
	func place_name(_id: String) -> String:
		return "Zajezdnia (noc)"

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	root.get_node("Places").autostart = false
	_run()

func _run() -> void:
	await process_frame
	for n: String in Art.NAMES:
		var fresh := Art.paint(n)
		var baked := Image.load_from_file(ProjectSettings.globalize_path(Art.DIR + n + ".png"))
		baked.convert(Image.FORMAT_RGBA8)
		_check(fresh.get_data() == baked.get_data(), n + ".png is not a fresh bake (tools/bake_chalk.gd)")
		_check(maxi(baked.get_width(), baked.get_height()) <= 512 or n.begins_with("wall"), n + ".png is too big")
		var seen := {}
		for y in baked.get_height():
			for x in baked.get_width():
				seen[baked.get_pixel(x, y).to_html(false)] = true
		_check(seen.size() <= 24, "%s.png has %d colours" % [n, seen.size()])
	var sheet := Hand.picture("chalk")
	for ch in Art.TWICE + Art.ONCE + Art.YES + Art.NO:
		_check(Art.cells(ch) != Art.cells(Art.SCRIBBLE), "no drawing for '%s'" % ch)
		for c: int in Art.cells(ch):
			var used := sheet.get_region(Art.cell_rect(c)).get_used_rect()
			_check(used.has_area(), "the drawing of '%s' is empty" % ch)
			_check(used.position.x > 0 and used.position.y > 0 and used.end.x < Art.CELL.x and used.end.y < Art.CELL.y, "'%s' is cut by its cell: %s" % [ch, used])
	_check(Art.cells("ł") == Art.cells("Ł") and Art.cells("ł") != Art.cells("l"), "small letters are not written as capitals")
	_check(Art.cells("ß") == Art.cells(Art.SCRIBBLE), "an unknown letter has no scribble")

	var place := (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(place)
	current_scene = place
	await process_frame
	var board := place.get_node_or_null("ChalkBoard")
	_check(board != null and board.is_in_group("chalk_board"), "no chalk board in the cellar")
	if board != null:
		_check(board.written == "", "somebody is voting offline: " + board.written)
		var cfg: Dictionary = board.get("_cfg")
		for name: String in ["Zdzisław Żółć", "WWWWWWWWWWWWWW", "ŻŻŻŻŻŻŻŻŻŻŻŻŻŻ", "MMMMMMMMMMMMMM"]:
			for i in 3:
				var img := Image.create(Art.BOARD.x, Art.BOARD.y, false, Image.FORMAT_RGBA8)
				var box: Rect2 = board.call("_line", img, name, cfg["names"][i], 3 + i, "nameMaxX")
				_check(box.end.x <= float(cfg["nameMaxX"]) + 14.0 and box.end.y < Art.BOARD.y - 22, "'%s' leaves the patch: %s" % [name, box])
		var vote := Vote.new()
		root.add_child(vote)
		board.watch(vote)
		var clean := _picture(board)
		vote.vote_open = true
		vote.rows = [{"name": "Ola", "answer": "yes"}, {"name": "Kuba", "answer": ""}]
		vote.vote_changed.emit()
		_check(board.written == "Jedziemy na: Zajezdnia (noc)?\nOla yes\nKuba ", "wrong words on the wall: " + board.written)
		var asked := _picture(board)
		_check(asked != clean, "nothing was drawn")
		vote.rows[1]["answer"] = "no"
		vote.vote_open = false
		vote.vote_changed.emit()
		_check(board.written.ends_with("Kuba no") and _picture(board) != asked, "no cross after a no")
		board.set("_keep", 0.01)
		await create_timer(0.1).timeout
		_check(board.written == "" and _picture(board) != asked, "the wall was not wiped")
	await _wall()
	if _fails.is_empty():
		print("CHALK OK")
	else:
		print("CHALK FAIL: " + "; ".join(_fails.slice(0, 8)))
	quit(0 if _fails.is_empty() else 1)

# The wall you wait at (#954): fits every picture shape, the longest name and word stay on it, only a change is drawn.
func _wall() -> void:
	var wall: Node = load("res://scripts/chalk_wait.gd").new()
	root.add_child(wall)
	var ola := [{"name": "Ola", "state": "inside"}]
	wall.say("Czekasz na kolegów", ola, "3:12", "Razem.")
	_check(wall.written == "Czekasz na kolegów\nOla inside\n3:12", "wrong words on the wall: " + wall.written)
	var pictures := {wall.shown.get_data(): "inside"}
	for state: String in ["clean", "caught", "time", "gone"]:
		ola[0]["state"] = state
		wall.say("Czekasz na kolegów", ola, "3:12", "Razem.")
		_check(not pictures.has(wall.shown.get_data()), "%s looks like %s" % [state, pictures.get(wall.shown.get_data(), "")])
		pictures[wall.shown.get_data()] = state
	var before: Image = wall.shown
	wall.say("Czekasz na kolegów", ola, "3:12", "Razem.")
	_check(wall.shown == before, "drawn again though nothing changed")
	for win: Vector2 in [Vector2(1280, 720), Vector2(1920, 1080), Vector2(1024, 768), Vector2(2560, 1080), Vector2(1280, 1024)]:
		wall.fit(win, true)
		wall.set("_names_of", "")
		var friends := []
		for n: String in ["WWWWWWWWWWWWWW", "Zdzisław Żółć", "ŻŻŻŻŻŻŻŻŻŻŻŻŻŻ"]:
			friends.append({"name": n, "state": ["caught", "time", "clean"][friends.size()]})
		wall.say("Czekasz na kolegów", friends, "12:34", "Gdy wszyscy skończą, wrócicie do piwnicy razem.")
		var view: TextureRect = wall.get("_view")
		_check(view.position.x <= 0.0 and view.position.y <= 0.0 and (view.position + view.size).x >= wall.pic.x and (view.position + view.size).y >= wall.pic.y, "the wall does not fill %s" % win)
		# everything that differs from the bare wall is chalk
		var bare := Hand.picture("wall")
		var used := Rect2i()
		for y in range(0, Art.WALL.y, 2):
			for x in range(0, Art.WALL.x, 2):
				if bare.get_pixel(x, y) != wall.shown.get_pixel(x, y):
					used = Rect2i(x, y, 1, 1) if not used.has_area() else used.expand(Vector2i(x, y))
		var sees := Rect2i(Vector2i(-view.position / (view.size.x / Art.WALL.x)), wall.pic)
		_check(sees.grow(-3).encloses(used), "chalk leaves a %s picture: %s in %s" % [win, used, sees])
	wall.queue_free()

static func _picture(board: Node) -> PackedByteArray:
	return board.picture.get_data()
