# Bribes in depot 6 (#1117, scripts/npc/guard_bribe.gd) against the real GuardBrain, player, RaidRun and numbers, on a flat
# floor whose metres are the depot's (so the noBribe rectangles of guards.json apply). Real physics frames.
#   godot --headless --path godot -s res://test/guard_bribe_test.gd --fixed-fps 60
# Prints "GUARD BRIBE OK" (exit 0) or "GUARD BRIBE FAIL: <reasons>" (exit 1). How the lines look on screen is not checked.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const RaidRunScript := preload("res://scripts/raid_run.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const Controls := preload("res://scripts/controls.gd")
const FPS := 60
const OUT := Vector3(0.0, 0.0, -30.0)    # by the station: nobody's ground
const FAR := Vector3(150.0, 0.0, -150.0)
const LOOT := ["medal", "extension_cord", "stone"]

var _fails: Array[String] = []
var _gs: Node
var _holder: Node3D
var _me: CharacterBody3D
var _thing: InteractableScript   # something under the crosshair
var _used := 0
var _bribe: GuardBribe
var _brains: Array[GuardBrain] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _wait(cond: Callable, secs: float) -> float:
	for i in int(secs * FPS) + 1:
		if cond.call():
			return i / float(FPS)
		await physics_frame
	return -1.0

func _world() -> void:
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(500, 1, 500)
	cs.shape = bs
	floor_body.add_child(cs)
	floor_body.position = Vector3(0, -0.5, 0)
	root.add_child(floor_body)
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-240, 0, -240), Vector3(240, 0, -240), Vector3(240, 0, 240), Vector3(-240, 0, 240)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	root.add_child(region)
	_holder = Node3D.new()
	root.add_child(_holder)
	var raid := RaidRunScript.new()
	raid.set("place_id", "depot")
	_holder.add_child(raid)
	raid.set("running", false)
	_me = (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(_me)
	_me.get_node("Stealth").set_physics_process(false)   # the test sets the levels itself
	_thing = InteractableScript.new()
	_thing.prompt_text = "cos"
	_thing.max_distance = 3.0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 0.6, 0.1)
	shape.shape = box
	_thing.add_child(shape)
	root.add_child(_thing)
	_thing.used.connect(func(): _used += 1)
	var map := root.get_world_3d().navigation_map
	for i in 600:
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			break
		await physics_frame

# One man at his post facing -Z.
func _guard(variant: String, at: Vector3, id := "T") -> GuardBrain:
	var def := {"id": id, "variant": variant, "speed": 1.2, "runSpeed": 4.0, "start": 0,
		"route": [{"x": at.x, "z": at.z, "pause_s": 1000.0, "look_yaw": 0}]}
	var g := GuardPatrol.create(def, GameData.load_data("depot6/guards")["tuning"], true)
	_holder.add_child(g)
	var b := GuardBrain.attach(g)
	b.cfg["arrivalGrace"] = 0.0
	b.cfg["coneSway"] = 0.0
	_brains.append(b)
	return b

# Fresh men, a fresh bag, 100 rubles, no cuffs; `men` = [[variant, post]], `bribes` = with depot 6's bribe block.
func _new(men: Array, bribes := true, money := 100) -> void:
	_show(FAR, 0.0)
	if _bribe != null:
		_bribe.queue_free()
		_bribe = null
	for b in _brains:
		b.guard.queue_free()
	_brains.clear()
	await _frames(3)
	_me.get_node("Cuffs").take_off()
	_gs.state["money"] = money
	_gs.state["bag"] = []
	_gs.state["confiscated"] = {}
	for id in LOOT:
		_gs.bag_add(id)
	for m in men:
		_guard(m[0], m[1])
	if bribes:
		_bribe = GuardBribe.create(GameData.load_data("depot6/guards")["bribe"], _brains.duplicate())
		_holder.add_child(_bribe)
	await _frames(3)

# The player in front of `post`, seen.
func _show(at: Vector3, vis := 0.8) -> void:
	_me.global_position = at
	_me.rotation = Vector3.ZERO   # a cuffing scene leaves him turned at the guard
	(_me.get_node("Head") as Node3D).rotation = Vector3.ZERO
	var st := _me.get_node("Stealth")
	st.set("visibility", vis)
	st.set("light", vis)
	_thing.global_position = at + Vector3(0.0, 1.6, -1.0)

func _front(post: Vector3) -> Vector3:
	return post + Vector3(0.0, 0.0, -6.0)

func _cuffs() -> Node:
	return _me.get_node("Cuffs")

func _hud() -> CanvasLayer:
	return _me.get_node_or_null("BribeHud")

func _offer_up() -> bool:
	return _hud() != null and _hud().offer_left > 0.0

func _peace_up() -> bool:
	return _hud() != null and _hud().peace_left > 0.0

func _says(b: GuardBrain, key: String) -> bool:
	var say := b.guard.get_node_or_null("Says") as Label3D
	return say != null and say.visible and (GameData.load_data("guards")["GUARD_LINES"][key] as Array).any(
			func(l: Dictionary) -> bool: return l["ru"] == say.text)

func _press_e() -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = Controls.key_of("interact") as Key
		ev.pressed = down
		Input.parse_input_event(ev)
		await _frames(4 if down else 2)

# Seen in front of the first man till the talk opens.
func _to_offer(post: Vector3) -> float:
	_show(_front(post))
	return await _wait(func(): return _brains[0].state == "shakedown", 15.0)

# True when he is cuffed for it, and no offer was ever on the screen on the way.
func _cuffed_without_offer(secs := 20.0) -> bool:
	var offered := [false]
	var t := await _wait(func():
		offered[0] = offered[0] or _offer_up()
		return _cuffs().cuffed, secs)
	return t >= 0.0 and not offered[0]

func _run() -> void:
	await process_frame
	root.get_node("Places").set("autostart", false)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	await _world()
	await _pays("kaban")
	await _pays("suchar")
	await _does_not_pay()
	await _poor()
	await _runs_away()
	await _zones()
	await _into_a_zone()
	await _peace_ends()
	await _others_cuff()
	await _interrupted()
	await _two_takers()
	if _fails.is_empty():
		print("GUARD BRIBE OK")
		quit(0)
	else:
		print("GUARD BRIBE FAIL: %s" % "; ".join(_fails))
		quit(1)

func _pays(who: String) -> void:
	await _new([[who, OUT]])
	var b := _brains[0]
	var dog := DogBrain.attach(b.guard)
	var t := await _to_offer(OUT)
	await _frames(20)
	var line: String = _hud().offer_label.text if _offer_up() else ""
	var d := _me.global_position.distance_to(b.guard.global_position)
	_check(t >= 0.0 and not _cuffs().cuffed and not _cuffs().grabbed, "%s: no talk (%s)" % [who, b.state])
	_check(line == "[E] Daj w łapę: 40 rub.   5 s" and _hud().offer_label.visible, "%s: offer line '%s'" % [who, line])
	_check(_says(b, "shakedown"), "%s: no shakedown line" % who)
	_check(_me.interactor.aimed == null, "%s: the thing under the crosshair still has E" % who)
	var used := _used
	await _press_e()
	await _frames(10)
	var id := _me.get_instance_id()
	_check(_gs.state["money"] == 60, "%s: money %s, want 60" % [who, _gs.state["money"]])
	_check(_used == used, "%s: E also used the thing under the crosshair" % who)
	_check(_says(b, "bribed") and b.state in ["return", "patrol"], "%s: after paying %s" % [who, b.state])
	_check(not _cuffs().cuffed and (_gs.state["bag"] as Array).size() == 3, "%s: cuffed or bag touched" % who)
	_check(not _offer_up() and _peace_up() and _hud().peace_label.text == "Przymykają oko: 30 s", "%s: peace line '%s'" % [who, _hud().peace_label.text])
	_check(b.peace.has(id) and dog.peace.has(id), "%s: guard or dog not at peace" % who)
	await _frames(10)
	_check(_me.interactor.aimed == _thing, "%s: E not given back to the crosshair" % who)
	await _press_e()
	_check(_used == used + 1, "%s: the thing cannot be used after paying" % who)
	_show(_front(OUT))
	var again := await _wait(func(): return b.state in ["suspicious", "check", "chase", "shakedown", "caught"], 27.0)
	var back := await _wait(func(): return b.state == "shakedown", 15.0)
	print("%s: talk after %.1f s at %.2f m, line '%s'; paid: money 100 -> %s, ignored in plain view %s, stopped again %.1f s after that; dog at peace %s" % [
			who, t, d, line, _gs.state["money"], "27 s" if again < 0.0 else "only %.1f s" % again, back, "yes"])
	_check(again < 0.0, "%s: noticed %.1f s into the bought peace" % [who, again])
	_check(back >= 0.0, "%s: never again after the peace (%s)" % [who, b.state])
	# Kapiszon did not take the money: he notices, chases and cuffs, and the bought peace is over.
	await _new([[who, OUT]])
	await _to_offer(OUT)
	await _press_e()
	var k := _guard("kapiszon", OUT + Vector3(2.0, 0.0, 0.0), "K")
	k.bribe = _bribe
	_bribe.brains.append(k)
	_show(_front(OUT))
	var seen := await _wait(func(): return k.state == "chase", 10.0)
	var cuffed := await _cuffed_without_offer()
	print("%s paid, then Kapiszon: chase after %.1f s, cuffed %s, peace line gone %s" % [who, seen, cuffed, not _peace_up()])
	_check(seen >= 0.0 and cuffed, "%s paid: Kapiszon did not cuff" % who)
	_check(not _peace_up(), "%s paid: the peace line stayed after Kapiszon's cuffs" % who)

func _does_not_pay() -> void:
	await _new([["kaban", OUT]])
	await _to_offer(OUT)
	var t := await _wait(func(): return _brains[0].state == "caught", 8.0)
	await _wait(func(): return _cuffs().cuffed, 8.0)
	print("not paid: cuffing after %.1f s (window 5), cuffed %s, bag %s, money %s" % [t, _cuffs().cuffed, _gs.state["bag"], _gs.state["money"]])
	_check(t > 4.5 and t < 5.5, "not paid: cuffing after %.2f s" % t)
	_check(_cuffs().cuffed and (_gs.state["bag"] as Array).is_empty() and _gs.state["money"] == 100, "not paid: not cuffed, bag %s" % [_gs.state["bag"]])
	_check(not _offer_up(), "not paid: the line stayed")

func _poor() -> void:
	await _new([["suchar", OUT]], true, 39)
	_show(_front(OUT))
	var ok := await _cuffed_without_offer()
	print("39 rubles: cuffed with no offer %s, money %s" % [ok, _gs.state["money"]])
	_check(ok and _gs.state["money"] == 39, "poor: offer or not cuffed")

func _runs_away() -> void:
	await _new([["kaban", OUT]])
	var b := _brains[0]
	await _to_offer(OUT)
	var at: Vector3 = b.guard.global_position + Vector3(0.0, 0.0, -3.5)
	_show(at)
	var t := await _wait(func(): return b.state == "chase", 1.0)
	_check(t >= 0.0 and not _offer_up(), "3.5 m away: %s, line %s" % [b.state, _offer_up()])
	var money: Variant = _gs.state["money"]
	var ok := await _cuffed_without_offer()
	print("3.5 m away: chase after %.2f s, caught: cuffs with no second offer %s" % [t, ok])
	_check(ok and _gs.state["money"] == money, "ran: a second offer, or no cuffs")
	# Back on patrol he talks again.
	var home := await _wait(func(): return b.state == "patrol", 30.0)
	_check(home >= 0.0, "ran: never back on patrol (%s)" % b.state)
	_show(FAR, 0.0)
	_cuffs().take_off()
	await _frames(int(36.0 * FPS))   # past the peace after cuffs and the grace
	_gs.bag_add("stone")
	_check((await _to_offer(OUT)) >= 0.0, "back on patrol: no offer (%s)" % b.state)

func _zones() -> void:
	for z in [["works", Vector3(0, 0, 100)], ["warehouse yard", Vector3(70, 0, 42)], ["wagon graveyard", Vector3(60, 0, 112)]]:
		for who in ["kaban", "suchar"]:
			await _new([[who, z[1]]])
			_check(_bribe.no_bribe(_front(z[1])), "%s is not a noBribe rect" % z[0])
			_show(_front(z[1]))
			var ok := await _cuffed_without_offer()
			print("%s in the %s: cuffs with no offer %s, money %s" % [who, z[0], ok, _gs.state["money"]])
			_check(ok and _gs.state["money"] == 100, "%s %s: offer or not cuffed" % [who, z[0]])
	await _new([["kaban", OUT]])
	for p in [Vector3(27.1, 0, 30), Vector3(31.5, 0, 33), Vector3(0, 0, 12.7), Vector3(55.9, 0, 40), Vector3(0, 0, -30), Vector3(60, 0, 91.9)]:
		_check(not _bribe.no_bribe(p), "%s should be bribe ground" % p)

func _into_a_zone() -> void:
	for gap in [1.0, 2.5]:
		await _new([["kaban", OUT]])
		var b := _brains[0]
		await _to_offer(OUT)
		b.guard.global_position = Vector3(0.0, 0.05, 13.5 - gap)
		b.guard.reset_physics_interpolation()
		_show(Vector3(0.0, 0.0, 13.5))
		await _frames(2)
		var first := b.state
		var ok := await _cuffed_without_offer()
		print("into the works during the talk, %.1f m from him: %s, then cuffed %s" % [gap, first, ok or _cuffs().cuffed])
		_check(first == ("caught" if gap < 1.1 else "chase"), "into a zone at %.1f m: %s" % [gap, first])
		_check(_cuffs().cuffed and _gs.state["money"] == 100 and not _offer_up(), "into a zone at %.1f m: not cuffed" % gap)

func _peace_ends() -> void:
	# The bought peace ends on stepping into a rectangle, with a warning to the man in earshot.
	await _new([["kaban", OUT]])
	var b := _brains[0]
	await _to_offer(OUT)
	await _press_e()
	var id := _me.get_instance_id()
	b.guard.global_position = Vector3(0.0, 0.05, 9.0)
	b.guard.reset_physics_interpolation()
	_show(Vector3(0.0, 0.0, 14.0), 0.0)
	await _frames(3)
	var say := (b.guard.get_node("Says") as Label3D).text
	print("bought peace, into the works: peace in the brain %s, line gone %s, he says '%s'" % [b.peace.has(id), not _peace_up(), say])
	_check(not b.peace.has(id) and not _peace_up() and _says(b, "warn"), "bought peace did not end in the works: '%s'" % say)
	# Running out on open ground: the same warning.
	await _new([["kaban", OUT]])
	b = _brains[0]
	await _to_offer(OUT)
	await _press_e()
	_show(b.guard.global_position + Vector3(4.0, 0.0, 0.0), 0.0)   # beside him, within earshot
	var t := await _wait(func(): return _says(b, "warn"), 32.0)
	print("bought peace on open ground: warned after %.1f s" % t)
	_check(t > 29.0 and t < 31.0 and not _peace_up(), "bought peace: warned after %.1f s" % t)
	# The 30 s after cuffs is not touched by the rectangles.
	await _new([["kaban", OUT]], true, 0)
	b = _brains[0]
	_show(_front(OUT))
	await _cuffed_without_offer()
	_show(Vector3(0.0, 0.0, 14.0))
	await _frames(FPS)
	print("after cuffs, into the works: peace in the brain %s" % b.peace.has(id))
	_check(b.peace.has(id), "the peace after cuffs ended in a rectangle")

func _others_cuff() -> void:
	for who in ["kapiszon", "musor"]:
		await _new([[who, OUT]])
		_show(_front(OUT))
		var ok := await _cuffed_without_offer()
		print("%s on open ground: cuffs %s, money %s" % [who, ok, _gs.state["money"]])
		_check(ok and _gs.state["money"] == 100, "%s: offer or not cuffed" % who)
	# A place with no bribe block (farm, car park): the same "kaban" cuffs.
	await _new([["kaban", OUT]], false)
	_show(_front(OUT))
	var ok := await _cuffed_without_offer()
	print("kaban with no bribe block (farm, car park): cuffs %s" % ok)
	_check(ok and _brains[0].bribe == null, "no bribe block: not cuffed")
	_check(not GameData.load_data("guards").has("bribe"), "the shared guards data has a bribe block")

func _interrupted() -> void:
	# Another guard gets to him during the talk.
	await _new([["kaban", OUT]])
	var b := _brains[0]
	await _to_offer(OUT)
	var k := _guard("musor", OUT + Vector3(0.0, 0.0, -30.0), "M")
	k.bribe = _bribe
	_bribe.brains.append(k)
	k._catch(_me)
	await _frames(2)
	print("Musor catches during the talk: Musor %s, Kaban %s, line gone %s" % [k.state, b.state, not _offer_up()])
	_check(k.state == "caught" and b.state != "shakedown" and not _offer_up(), "Musor during the talk: %s / %s" % [k.state, b.state])
	# A bottle on the head.
	await _new([["kaban", OUT]])
	b = _brains[0]
	await _to_offer(OUT)
	b.stagger(_me.global_position, _me)
	await _frames(2)
	print("bottle during the talk: %s, line gone %s" % [b.state, not _offer_up()])
	_check(b.state == "stagger" and not _offer_up(), "bottle: %s" % b.state)
	await _press_e()
	_check(_gs.state["money"] == 100, "paid with no offer")
	# A screen stops his game, he is leaving the raid, somebody has cuffed him: the offer goes.
	for how in ["stopped", "leaving", "cuffed"]:
		await _new([["kaban", OUT]])
		b = _brains[0]
		await _to_offer(OUT)
		var raid := _holder.get_node("RaidRun")
		if how == "stopped":
			_me.process_mode = Node.PROCESS_MODE_DISABLED
		elif how == "leaving":
			raid.set("_leaving", true)
		else:
			_cuffs().put_on()
		await _frames(2)
		var gone := _bribe.offers.is_empty() and b.state != "shakedown" and not _offer_up()
		print("player %s during the talk: offer gone %s (%s)" % [how, gone, b.state])
		_check(gone and not _bribe.pay(_me) and _gs.state["money"] == 100, "%s: offer still there (%s)" % [how, b.state])
		_me.process_mode = Node.PROCESS_MODE_INHERIT
		raid.set("_leaving", false)

func _two_takers() -> void:
	await _new([["kaban", OUT], ["suchar", OUT + Vector3(2.0, 0.0, 0.0)]])
	_show(_front(OUT) + Vector3(1.0, 0.0, 0.0))
	var t := await _wait(func(): return _brains.all(func(b: GuardBrain) -> bool: return b.state == "shakedown"), 15.0)
	var left: float = _bribe.offers.values()[0]["left"] if not _bribe.offers.is_empty() else -1.0
	await _press_e()
	await _frames(5)
	print("both takers: both in the talk %s (%.1f s left), one payment: money %s, states %s / %s" % [t >= 0.0, left, _gs.state["money"],
			_brains[0].state, _brains[1].state])
	_check(t >= 0.0 and _gs.state["money"] == 60 and _bribe.offers.is_empty(), "two takers: %s / %s, money %s" % [
			_brains[0].state, _brains[1].state, _gs.state["money"]])
