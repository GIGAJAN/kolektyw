# Headless test: the HUD counts ALL guards and dogs (#1284), each bar on its own. HAŁAS is red exactly when some guard or dog
# hears you, WIDOCZNOŚĆ and the eye exactly when some guard sees you; nobody calms anybody else.
#   godot --headless --path godot -s res://test/hud_all_watchers_test.gd --fixed-fps 60 [-- layouts=700 seed=1284]
# Prints "HUD ALL WATCHERS OK" (exit 0) or "HUD ALL WATCHERS FAIL: <reasons>" (exit 1), and the counts.
#  a) random layouts (1-3 guards, dogs, walls, torches, floors; crouch, walk, run) around the local player, and around a guest
#     and the host at once (the guest through a stand-in, NetGuards._pack_hud and _hud onto a real eye and bars). The truth is
#     asked from every guard's _perceive_player and every dog's perceive, never from the merged tick.
#  b) fixed cases by name: the ones of the audit of #1258, a guard who leaves, a dog that hears you standing, a torch.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Sense := preload("res://scripts/stealth_sense.gd")
const PlayerScene := preload("res://scenes/player.tscn")
const HOME := Vector3(0, 0.05, 0)       # the local player (the host in a joint raid)
const AWAY := Vector3(300, 0.05, 0)     # the guest
const STATES := ["crouch", "walk", "run"]
const FLOORS := ["concrete", "concrete", "gravel", "metal", "glass", "dirt", "grass", "sand"]
const LAYOUTS := 1500                   # well under a minute; `-- layouts=700` repeats the PR's numbers
const GUEST_EVERY := 4                  # one joint layout for this many lone ones
const SHOWN := 4                        # failing layouts printed per kind

class FakeRaid:
	var raid_place := "depot"
	var waiting := false

class FakeNet extends Node:
	var online := true
	var is_host := false
	var raid := FakeRaid.new()

class Holder extends Node:
	var place_id := "depot"
	var guards: Array[GuardPatrol] = []

var _root: Node3D
var _me: CharacterBody3D       # the local player / the host
var _guest: CharacterBody3D    # the guest's own machine
var _stand: NetGuards.StandIn  # the guest as the host's guards sense him
var _sync: NetGuards           # only its _pack_hud and _hud are used (no network)
var _holder: Holder
var _guards: Array[GuardPatrol] = []
var _brains: Array[GuardBrain] = []
var _dogs: Array[DogBrain] = []
var _walls: Array[StaticBody3D] = []
var _rng := RandomNumberGenerator.new()
var _fails: Array[String] = []
var _count := {}
var _shown := {}

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)
		print("  FAIL: %s" % why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame

# ---- the world -------------------------------------------------------------------------------------------------------

func _box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	_root.add_child(body)
	return body

func _player(at: Vector3, in_group: bool) -> CharacterBody3D:
	var p := PlayerScene.instantiate() as CharacterBody3D
	_root.add_child(p)
	if not in_group:
		p.remove_from_group("player")   # on the host's machine he is not there, only his stand-in is
	p.global_position = at
	p.set_physics_process(false)
	p.set_process(false)
	p.stealth.set_process(false)    # the test writes his numbers
	return p

func _guard(cfg: Dictionary) -> void:
	var guard := GuardPatrol.create({"id": "T%d" % _guards.size(), "variant": "suchar", "speed": 1.6, "runSpeed": 5.4, "start": 0,
		"route": [{"x": 0, "z": -200, "pause_s": 1000.0, "look_yaw": 0}]}, cfg["tuning"], true)
	_root.add_child(guard)
	guard.drive_enabled = false
	guard.set_physics_process(false)
	var brain := GuardBrain.attach(guard)
	brain.set_physics_process(false)
	brain.age = 100.0   # past arrivalGrace
	var dog := DogBrain.attach(guard)
	dog.set_physics_process(false)
	dog.age = 100.0
	_guards.append(guard)
	_brains.append(brain)
	_dogs.append(dog)

func _build() -> void:
	_root = Node3D.new()
	root.add_child(_root)
	_box(Vector3(800, 1, 300), Vector3(150, -0.5, 0))
	_me = _player(HOME, true)
	_guest = _player(AWAY, false)
	_guest.collision_layer = 0   # on the host's machine he has no body: a ray to his stand-in must not hit it
	var cfg := GameData.load_data("depot6/guards")
	for i in 6:
		_guard(cfg)
		_walls.append(_box(Vector3(2, 2, 0.3), Vector3(0, -50, 0)))
	_holder = Holder.new()
	_holder.guards = _guards
	_root.add_child(_holder)
	_stand = NetGuards.StandIn.new()
	_stand.placed = true
	_stand.age = 0.0
	var eye := NetGuards.RemoteEye.new()
	eye.name = "StealthEye"
	_stand.add_child(eye)
	var bar := NetGuards.RemoteBar.new()
	bar.name = "NoiseBar"
	_stand.add_child(bar)
	_root.add_child(_stand)
	_stand.global_position = AWAY
	_sync = NetGuards.new()   # not in the tree: nothing of it runs by itself
	var net := FakeNet.new()
	_root.add_child(net)
	_sync._net = net
	_sync._here = _holder
	_sync.player_fn = func(): return _guest

func _park(i: int) -> void:
	_guards[i].global_position = Vector3(-200.0 + i * 5.0, 0.0, -140.0)
	_brains[i]._looking = false
	_guards[i].model.clear_look()
	_walls[i].global_position = Vector3(0, -50, 0)

# Puts guard `i` at `at` (metres from `origin`), facing `yaw` off the line to the player, with a wall `wall` (a share of the
# way from the player to him, 0 = none).
func _place(i: int, origin: Vector3, at: Vector3, yaw: float, torch: bool, wall := 0.0, size := Vector2(8, 5)) -> void:
	var guard := _guards[i]
	_brains[i]._sway_t = _rng.randf() * 4.0   # the brain rolls it unseeded: the same seed, the same layouts
	guard.global_position = origin + at
	guard.global_position.y = 0.0
	guard.rotation.y = atan2(at.x, at.z) + yaw   # 0 = straight at the player
	guard.model.set_torch(torch)
	_dogs[i].global_position = guard.global_position + Vector3(0.5, 0.0, 0.3)
	if wall <= 0.0:
		_walls[i].global_position = Vector3(0, -50, 0)
		return
	((_walls[i].get_child(0) as CollisionShape3D).shape as BoxShape3D).size = Vector3(size.x, size.y, 0.3)
	_walls[i].global_position = Vector3(origin.x + at.x * wall, size.y * 0.5, origin.z + at.z * wall)
	_walls[i].rotation.y = atan2(at.x, at.z)

# His numbers, on the player and (for the guest) on the stand-in too.
func _numbers(p: CharacterBody3D, n: Dictionary) -> void:
	var st: Node = p.stealth
	for k: String in ["stance", "move", "surface", "noise", "visibility", "light"]:
		st.set(k, n[k])
	if p == _guest:
		_stand.stealth.stance = n["stance"]
		_stand.stealth_move = n["move"]
		_stand.stealth_noise = n["noise"]
		_stand.stealth_visibility = n["visibility"]
		_stand.stealth_light = n["light"]

func _man(state: String, surface: String, light: float, load_share: float, cart := 0.0) -> Dictionary:
	var stance := "crouch" if state == "crouch" else "stand"
	var move := "run" if state == "run" else ("still" if state == "still" else "walk")
	var speed: float = {"still": 0.0, "crouch": 0.45, "walk": 0.62, "run": 1.0}[state]
	return {"stance": stance, "move": move, "surface": surface, "light": light,
		"noise": maxf(cart, Sense.noise(stance, move, surface, {"load": load_share})),
		"visibility": Sense.visibility(light, stance, speed, {})}

# Nothing of the last case stays on anybody's HUD.
func _wipe() -> void:
	for eye: Node in [_me.get_node("StealthEye"), _stand.get_node("StealthEye")]:
		for m: StringName in eye.get_meta_list():
			eye.remove_meta(m)
		eye.call("set_tick", {})
	for bar: Node in [_me.get_node("NoiseBar"), _guest.get_node("NoiseBar")]:
		(bar.get("_dogs") as Dictionary).clear()
		bar.call("_pick_dog")
	(_stand.get_node("NoiseBar") as NetGuards.RemoteBar).dogs.clear()
	_sync._put_hud({}, -1, 0.0, {})

# The brains and dogs of `who` look and listen, twice (the second round is what a game in progress has).
func _sense_all(who: Array, dogs: Array, players: Array) -> void:
	for round_ in 2:
		for i in _guards.size():   # each guard and then his dog, as in the scene
			if who.has(i):
				_brains[i]._sense(0.1, players)
			if dogs.has(i):
				_dogs[i]._sense(0.2, players)

# What the HUD of `p` says. For the guest: what the host packs for his stand-in, on his own eye and bars.
func _hud(p: CharacterBody3D) -> Dictionary:
	if p == _guest:
		_sync._hud(_sync._pack_hud(_stand))
	var noise_bar: Node = p.get_node("NoiseBar")
	var vis_bar: Node = p.get_node("VisibilityBar")
	var eye: Node = p.get_node("StealthEye")
	noise_bar.call("_process", 0.001)
	vis_bar.call("_process", 0.001)
	var seen := false
	if eye.has_method("seeing"):
		seen = bool(eye.call("seeing"))
	else:   # main before #1284: what its _process computes
		var t: Dictionary = eye.get("tick")
		seen = t.has("vis") and float(t["vis"]) <= 100.0 and float(Sense.level(p.stealth.visibility)) >= float(t["vis"])
	return {"noise": bool(noise_bar.call("over_a_tick")), "vis": bool(vis_bar.call("over_the_tick")), "eye": seen,
		"flash": bool(eye.call("hearing_over")), "dog": String(noise_bar.call("dog_state")),
		"noise_tick": float(noise_bar.get("guard_tick")), "dog_tick": float(noise_bar.get("dog_tick")), "vis_tick": float(vis_bar.get("guard_tick"))}

# Who really hears and sees `p` (as the guards and dogs sense him), asked one by one.
func _truth(p: Node3D, who: Array, dogs: Array) -> Dictionary:
	var out := {"guard_hears": false, "dog_hears": false, "sees": false, "torch_only": true, "each": []}
	for i: int in who:
		var r: Dictionary = _brains[i]._perceive_player(p)
		var hears := float(r["hear"]) >= 1.0
		var sees := float(r["sight"]) >= 1.0
		out["guard_hears"] = out["guard_hears"] or hears
		out["sees"] = out["sees"] or sees
		if sees and float(r["inputs"]["beam"]) <= float(r["inputs"]["vis"]):
			out["torch_only"] = false
		var line := "g%d %.1f m sight %.2f hear %.2f beam %.2f" % [i, r["dist"], r["sight"], r["hear"], r["inputs"]["beam"]]
		if dogs.has(i):
			var d: Dictionary = _dogs[i].perceive(p)
			out["dog_hears"] = out["dog_hears"] or bool(d["hear"])
			line += " | dog %.1f m hear %.2f" % [d["dist"], d["margin"]]
		(out["each"] as Array).append(line)
	out["hears"] = out["guard_hears"] or out["dog_hears"]
	return out

# ---- a) random layouts -------------------------------------------------------------------------------------------------

func _add(key: String, n := 1) -> void:
	_count[key] = int(_count.get(key, 0)) + n

func _tally(tag: String, what: String, real: bool, shows: bool, detail: Callable) -> bool:
	if real == shows:
		return false
	var key := "%s %s %s" % [tag, what, "calm" if real else "false"]
	_add(key)
	_shown[key] = int(_shown.get(key, 0)) + 1
	if int(_shown[key]) <= SHOWN:
		print("  %s: %s" % [key, detail.call()])
	return true

# Random guards (slots `first`..`first+2`) round `origin`. Returns [who, with dogs].
func _random_guards(first: int, origin: Vector3) -> Array:
	var who: Array = []
	var dogs: Array = []
	var n := _rng.randi_range(1, 3)
	for k in 3:
		var i := first + k
		if k >= n:
			_park(i)
			continue
		who.append(i)
		var dist := _rng.randf_range(4.0, 52.0)
		if _rng.randf() < 0.4:
			dist = _rng.randf_range(4.0, 22.0)   # where eyes work
		var bearing := _rng.randf() * TAU
		var yaw := _rng.randf_range(-0.9, 0.9) if _rng.randf() < 0.6 else _rng.randf_range(-PI, PI)
		var wall := _rng.randf_range(0.15, 0.85) if _rng.randf() < 0.4 else 0.0
		var at := Vector3(sin(bearing) * dist, 0.0, cos(bearing) * dist)
		_place(i, origin, at, yaw, _rng.randf() < 0.5, wall, Vector2(_rng.randf_range(1.0, 12.0), _rng.randf_range(1.2, 6.0)))
		if _rng.randf() < 0.5:
			dogs.append(i)
	return [who, dogs]

# One layout, three states. `players`: [[tag, whose HUD, what the brains sense]].
func _layout(number: int, players: Array, who: Array, dogs: Array) -> void:
	await _ticks(2)   # walls and models in place
	var man := []
	for _p in players:
		var light := pow(_rng.randf(), 2.0)
		man.append({"floor": FLOORS[_rng.randi() % FLOORS.size()], "light": light, "load": _rng.randf(),
			"cart": _rng.randf_range(0.8, 1.2) if _rng.randf() < 0.05 else 0.0})
	var sensed := players.map(func(e): return e[2])
	for state: String in STATES:
		_wipe()
		for i in players.size():
			var m: Dictionary = man[i]
			_numbers(players[i][1], _man(state, m["floor"], m["light"], m["load"], m["cart"]))
		_sense_all(who, dogs, sensed)
		for i in players.size():
			var tag: String = players[i][0]
			var p: CharacterBody3D = players[i][1]
			var h := _hud(p)
			var t := _truth(players[i][2], who, dogs)
			_add(tag + " checks")
			_add(tag + " heard", int(t["hears"]))
			_add(tag + " seen", int(t["sees"]))
			var detail := func() -> String:
				return "layout %d %s, %s noise %.3f vis %.3f | ticks noise %.1f dog %.1f vis %.1f | %s" % [number, state,
					p.stealth.surface, p.stealth.noise, p.stealth.visibility, h["noise_tick"], h["dog_tick"], h["vis_tick"], "; ".join(t["each"])]
			_tally(tag, "HAŁAS", t["hears"], h["noise"], detail)
			if _tally(tag, "WIDOCZNOŚĆ", t["sees"], h["vis"], detail) and t["sees"] and t["torch_only"]:
				_add(tag + " WIDOCZNOŚĆ calm, seen only by a torch")
			_tally(tag, "eye open", t["sees"], h["eye"], detail)
			_tally(tag, "eye flash", t["guard_hears"], h["flash"], detail)
			_tally(tag, "dog ears", t["dog_hears"], h["dog"] in ["hear", "both"], detail)

func _random(layouts: int, seed_: int) -> void:
	_rng.seed = seed_
	print("random layouts: %d lone and %d joint, x %d states, seed %d" % [layouts, layouts / GUEST_EVERY, STATES.size(), seed_])
	for n in layouts:
		for i in range(3, 6):
			_park(i)
		var g := _random_guards(0, HOME)
		await _layout(n, [["lone", _me, _me]], g[0], g[1])
	for n in layouts / GUEST_EVERY:
		var host := _random_guards(0, HOME)
		var friend := _random_guards(3, AWAY)
		await _layout(n, [["host", _me, _me], ["guest", _guest, _stand]], host[0] + friend[0], host[1] + friend[1])
	print("%-6s %7s %7s %7s | %-14s %-14s %-14s %-14s %-14s" % ["", "checks", "heard", "seen", "HAŁAS", "WIDOCZNOŚĆ", "eye open", "eye flash", "little dog"])
	print("%-6s %7s %7s %7s | %s" % ["", "", "", "", "calm though somebody notices / false red"])
	for tag: String in ["lone", "host", "guest"]:
		var cells := []
		for what: String in ["HAŁAS", "WIDOCZNOŚĆ", "eye open", "eye flash", "dog ears"]:
			var calm := int(_count.get("%s %s calm" % [tag, what], 0))
			var false_ := int(_count.get("%s %s false" % [tag, what], 0))
			cells.append("%-14s" % ("%d / %d" % [calm, false_]))
			_check(calm + false_ == 0, "random, %s: %s calm %d, false %d" % [tag, what, calm, false_])
		print("%-6s %7d %7d %7d | %s" % [tag, _count.get(tag + " checks", 0), _count.get(tag + " heard", 0), _count.get(tag + " seen", 0), " ".join(cells)])
	print("of the calm WIDOCZNOŚĆ, seen only by a torch: lone %d, host %d, guest %d" % [_count.get("lone WIDOCZNOŚĆ calm, seen only by a torch", 0),
		_count.get("host WIDOCZNOŚĆ calm, seen only by a torch", 0), _count.get("guest WIDOCZNOŚĆ calm, seen only by a torch", 0)])

# ---- b) fixed cases ----------------------------------------------------------------------------------------------------

# Guards for one case: [metres along x (+ right, - left), wall between, torch, dog]. Facing the player.
func _set_up(rows: Array, origin := HOME, first := 0) -> Array:
	var who: Array = []
	var dogs: Array = []
	for k in 3:
		var i := first + k
		if k >= rows.size():
			_park(i)
			continue
		var row: Array = rows[k]
		_place(i, origin, Vector3(row[0], 0, 0), 0.0, row[2], 0.6 if row[1] else 0.0, Vector2(8, 6))
		who.append(i)
		if row[3]:
			dogs.append(i)
	return [who, dogs]

# The HUD of the local player for these guards and this man; every case is held to the truth.
func _fixed(name_: String, rows: Array, man: Dictionary) -> Dictionary:
	for i in range(3, 6):
		_park(i)
	var g := _set_up(rows)
	await _ticks(2)
	_wipe()
	_numbers(_me, man)
	_sense_all(g[0], g[1], [_me])
	var h := _hud(_me)
	var t := _truth(_me, g[0], g[1])
	print("%s: HAŁAS %s (tick %.1f, dog %.1f) WIDOCZNOŚĆ %s (tick %.1f) eye %s, dog %s | %s" % [name_, _red(h["noise"]),
		h["noise_tick"], h["dog_tick"], _red(h["vis"]), h["vis_tick"], _red(h["eye"]), h["dog"], "; ".join(t["each"])])
	_check(h["noise"] == t["hears"], "%s: HAŁAS %s, somebody hears %s" % [name_, _red(h["noise"]), t["hears"]])
	_check(h["vis"] == t["sees"] and h["eye"] == t["sees"], "%s: WIDOCZNOŚĆ %s eye %s, somebody sees %s" % [name_, _red(h["vis"]), _red(h["eye"]), t["sees"]])
	h["truth"] = t
	h["who"] = g[0]
	return h

static func _red(b: bool) -> String:
	return "red" if b else "calm"

func _named() -> void:
	print("fixed cases")
	var lit := 0.7
	# The audit of #1258: the near one behind a wall must not take WIDOCZNOŚĆ from the far one who sees.
	var h := await _fixed("run on metal, A 12.6 m behind a wall, B 25.3 m open", [[-12.6, true, true, false], [25.3, false, true, false]], _man("run", "metal", lit, 0.0))
	_check(h["truth"]["sees"] and h["truth"]["hears"], "metal case: B should see and somebody hear")
	h = await _fixed("walk, A 12 m behind a wall (deaf to it), B 13 m open", [[-12.0, true, false, false], [13.0, false, false, false]], _man("walk", "concrete", 0.1, 0.0))
	_check(h["truth"]["hears"], "walk case: B should hear")
	h = await _fixed("run, A 13 m behind a wall, B 25 m open", [[-13.0, true, true, false], [25.0, false, true, false]], _man("run", "concrete", lit, 0.0))
	h = await _fixed("two dogs, walk, the near one behind a wall", [[-12.0, true, false, true], [14.0, false, false, true]], _man("walk", "concrete", 0.05, 0.0))
	_check(h["truth"]["dog_hears"], "two dogs: the far dog should hear")
	h = await _fixed("two dogs, crouched on metal, the near one behind a wall", [[-4.0, true, false, true], [5.0, false, false, true]], _man("crouch", "metal", 0.05, 0.0))
	_check(h["truth"]["dog_hears"], "two dogs, crouched: the far dog should hear")
	h = await _fixed("torch on a dark man standing still at 10 m", [[10.0, false, true, false]], _man("still", "concrete", 0.05, 0.0))
	_check(h["truth"]["sees"], "torch case: he should be seen in the beam")
	h = await _fixed("the same, torch off", [[10.0, false, false, false]], _man("still", "concrete", 0.05, 0.0))
	await _leaving()
	await _dog_standing()
	await _joint()

# A guard who stops sensing takes only his own entry with him.
func _leaving() -> void:
	var man := _man("walk", "concrete", 0.3, 0.0)
	for how: String in ["staggered", "leaves you alone", "caught somebody", "goes out of range", "taken out of the scene", "freed"]:
		var g := _set_up([[6.0, false, false, false], [-11.0, false, false, false]])
		await _ticks(2)
		var eye: Node = _me.get_node("StealthEye")
		_wipe()
		_numbers(_me, man)
		_sense_all([g[0][1]], [], [_me])
		var far_alone := str(eye.get("tick"))
		_wipe()
		_sense_all(g[0], [], [_me])
		var both := str(eye.get("tick"))
		var near: GuardBrain = _brains[0]
		var spare: GuardPatrol = _guards[0]
		match how:
			"staggered":
				near.stagger(HOME)
			"leaves you alone":
				near.leave_alone(_me, 30.0)
			"caught somebody":
				near.set_state("caught")
				near._sense(0.1, [_me])
			"goes out of range":
				spare.global_position = HOME + Vector3(90, 0, 0)
				near._sense(0.1, [_me])
			"taken out of the scene":
				_root.remove_child(spare)
			"freed":
				spare.free()
		_brains[g[0][1]]._sense(0.1, [_me])
		var left := str(eye.get("tick"))
		# and when he was the only one, nothing hangs
		_wipe()
		if how == "freed" or how == "taken out of the scene":
			if how == "freed":
				_replace(0)
				spare = _guards[0]
				near = _brains[0]
			else:
				_root.add_child(spare)
		_revive(0)
		_place(0, HOME, Vector3(6, 0, 0), 0.0, false)
		await _ticks(2)
		_sense_all([0], [], [_me])
		var had := not (eye.get("tick") as Dictionary).is_empty()
		match how:
			"staggered":
				near.stagger(HOME)
			"leaves you alone":
				near.leave_alone(_me, 30.0)
			"caught somebody":
				near.set_state("caught")
				near._sense(0.1, [_me])
			"goes out of range":
				spare.global_position = HOME + Vector3(90, 0, 0)
				near._sense(0.1, [_me])
			"taken out of the scene":
				_root.remove_child(spare)
			"freed":
				spare.free()
		var after := str(eye.get("tick"))
		print("near guard %s: both %s, then %s (far alone %s); alone: then %s" % [how, both, left, far_alone, after])
		_check(both != far_alone, "%s: the near guard should lower the tick" % how)
		_check(left == far_alone, "near guard %s: the tick is %s, the far one's alone is %s" % [how, left, far_alone])
		_check(had and (eye.get("tick") as Dictionary).is_empty(), "only guard %s: the tick hangs: %s" % [how, after])
		if how == "freed":
			_replace(0)
		elif how == "taken out of the scene":
			_root.add_child(spare)
		_revive(0)
	# A holder who just falls silent while his game time runs on: dropped after eyeClaimSeconds by the next one's word.
	var g2 := _set_up([[6.0, false, false, false], [-11.0, false, false, false]])
	await _ticks(2)
	_wipe()
	_numbers(_me, man)
	_sense_all([g2[0][1]], [], [_me])
	var alone := str(_me.get_node("StealthEye").get("tick"))
	_wipe()
	_sense_all(g2[0], [], [_me])
	_brains[0].age += 1.0
	_brains[g2[0][1]]._sense(0.1, [_me])
	var now := str(_me.get_node("StealthEye").get("tick"))
	_check(now == alone, "a guard silent for 1 s of his time still holds the tick: %s, alone %s" % [now, alone])

func _revive(i: int) -> void:
	var b := _brains[i]
	b.set_state("patrol")
	b.peace.clear()
	b._stagger_wait = 0.0
	_guards[i].model.play("look_around")

func _replace(i: int) -> void:
	var cfg := GameData.load_data("depot6/guards")
	_guard(cfg)
	_guards[i] = _guards.pop_back()
	_brains[i] = _brains.pop_back()
	_dogs[i] = _dogs.pop_back()

# A dog that hears you while you stand, walk or run turns HAŁAS red; it goes when it stops hearing. Home has no bar.
func _dog_standing() -> void:
	var dog_i := 0
	for state: String in ["walk", "run", "still"]:
		# 16 m: past the guard's ears for a walk, inside the dog's; glass standing and panting is loud enough
		var g := _set_up([[16.0, false, false, true]])
		await _ticks(2)
		_wipe()
		var man := _man(state, "concrete", 0.05, 0.0)
		if state == "still":
			man["noise"] = 0.6
		_numbers(_me, man)
		_sense_all([], g[1], [_me])
		var h := _hud(_me)
		var hears: bool = _dogs[dog_i].perceive(_me)["hear"]
		var quiet := man.duplicate()
		quiet["noise"] = 0.0
		_numbers(_me, quiet)
		_dogs[dog_i]._sense(0.2, [_me])
		var later := _hud(_me)
		print("dog 16 m, %s, standing up: hears %s, HAŁAS %s, dog tick %.1f, little dog %s; quiet again: %s, %s" % [state, hears,
			_red(h["noise"]), h["dog_tick"], h["dog"], _red(later["noise"]), later["dog"]])
		_check(hears and h["noise"] and h["dog"] != "none", "dog hears a %s man: HAŁAS %s, little dog %s" % [state, _red(h["noise"]), h["dog"]])
		_check(not later["noise"] and later["dog"] == "none", "dog stopped hearing a standing man: HAŁAS %s, little dog %s" % [_red(later["noise"]), later["dog"]])
	# standing and unheard: nothing of the dog, though it smells you
	var g2 := _set_up([[8.0, false, false, true]])
	await _ticks(2)
	_wipe()
	var still := _man("still", "concrete", 0.05, 0.0)
	still["noise"] = 0.0
	_numbers(_me, still)
	_sense_all([], g2[1], [_me])
	_check(_hud(_me)["dog"] == "none", "a standing man the dog only smells must get no little dog")
	# crouched: a barked-out dog in the open must not turn the bar red over a listening one behind a wall
	var g3 := _set_up([[-4.0, true, false, true], [8.0, false, false, true]])
	await _ticks(2)
	_wipe()
	var sneak := _man("crouch", "concrete", 0.05, 0.0)
	sneak["noise"] = 0.27
	_numbers(_me, sneak)
	_dogs[1].state = "calm"
	_sense_all([], g3[1], [_me])
	var calm := _hud(_me)
	print("dog behind a wall listens, dog in the open is barked out: HAŁAS %s, dog tick %.1f" % [_red(calm["noise"]), calm["dog_tick"]])
	_check(not _dogs[0].perceive(_me)["hear"] and not calm["noise"], "a dog that is not listening turned HAŁAS red")
	_dogs[1].state = "heel"
	# a place with no stealth: the dog says nothing to the bar
	var bar: Node = _me.get_node("NoiseBar")
	bar.set("_off", true)
	_wipe()
	_numbers(_me, _man("run", "concrete", 0.05, 0.0))
	_sense_all([], g2[1], [_me])
	_check((bar.get("_dogs") as Dictionary).is_empty(), "a place with no stealth still took a dog")
	bar.set("_off", false)

# A joint raid: the host is looked at, the guest is listened to by two dogs. Each HUD is about its own man.
func _joint() -> void:
	var host := _set_up([[8.0, false, true, false]])
	var friend := _set_up([[14.0, true, false, true], [-16.0, false, false, true]], AWAY, 3)
	await _ticks(2)
	_wipe()
	var quiet := _man("still", "concrete", 0.8, 0.0)
	quiet["noise"] = 0.0
	_numbers(_me, quiet)
	_numbers(_guest, _man("walk", "metal", 0.02, 0.0))
	_sense_all(host[0] + friend[0], host[1] + friend[1], [_me, _stand])
	var mine := _hud(_me)
	var his := _hud(_guest)
	var t := _truth(_stand, friend[0], friend[1])
	print("joint raid: host HAŁAS %s WIDOCZNOŚĆ %s, dog %s | guest HAŁAS %s WIDOCZNOŚĆ %s, dog %s (tick %.1f) | guest: %s" % [_red(mine["noise"]),
		_red(mine["vis"]), mine["dog"], _red(his["noise"]), _red(his["vis"]), his["dog"], his["dog_tick"], "; ".join(t["each"])])
	_check(mine["vis"] and mine["eye"] and not mine["noise"] and mine["dog"] == "none", "the host's HUD should be about the host: %s" % mine)
	_check(t["dog_hears"] and not t["sees"] and his["noise"] and not his["vis"] and his["dog"] in ["hear", "both"],
		"the guest's HUD should be about the guest: %s" % his)

func _run() -> void:
	var args := {"layouts": LAYOUTS, "seed": 1284}
	for a: String in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2 and args.has(kv[0]):
			args[kv[0]] = int(kv[1])
	create_timer(600.0, true, false, true).timeout.connect(func():
		print("HUD ALL WATCHERS FAIL: timed out")
		quit(1))
	var t0 := Time.get_ticks_msec()
	seed(args["seed"])   # the models roll their idle poses (and so their torches) on the global one
	_build()
	await _ticks(10)
	await _named()
	await _random(args["layouts"], args["seed"])
	print("took %.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	_sync.free()
	if _fails.is_empty():
		print("HUD ALL WATCHERS OK")
		quit(0)
	else:
		print("HUD ALL WATCHERS FAIL: %d: %s" % [_fails.size(), "; ".join(_fails.slice(0, 6))])
		quit(1)
