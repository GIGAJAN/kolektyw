# The guard's dog (#542): a child of GuardPatrol (named "Dog") that walks at his heel, smells and hears the player, barks, and sends
# his guard to look at what it barks at. A port of the dog of src/raid/guardAI.js (updateDog) and DOG_TUNING in
# src/data/guards.js; numbers in data/dog.json.
# States:  heel -> alert -> bark -> calm -> heel
#   heel   walks at his right heel, a step behind him, on the walkable mesh (it never leaves the lead's length, so it never needs a path
#          of its own: the heel point is snapped to the mesh). Sniffs the air every `senseEvery`.
#   alert  it smells or hears you for `noticeTime` -> whines, stiffens, turns to you and strains on the lead for `alertFor`.
#   bark   barks every `barkEvery` (a 3D sound, and a noise: every guard that hears it comes to look), up to `barkFor` seconds;
#          every `reportEvery` it sends HIS guard to check: where you are if it can reach you, else where it stands.
#   calm   hoarse and tired of it: ignores you for `calmFor` seconds, then heel. Also: `loseAfter` seconds without a trace of you -> heel.
# LOOSE (#769): the guard lets it go in a chase (let_go). "loose": runs over the walkable mesh after that player, barking all the
#          way. Contact = a clear line to him within `sightRange`; stopped short of him (below a wagon or a ladder, at a shut door) the
#          nose counts too. Without contact it follows his last positions for `scentSeconds`, then goes to where the trail ends.
#          Within `stopDistance` -> it stands and snarls, `at_player`, signal reached_player once. No contact for `giveUpSeconds`,
#          `tireSeconds` in all, call_back() (the guard gave up) or a catch -> "return". It cannot open a door (a ray ahead of its
#          nose) or leave the mesh (no ladders, no ledges). Numbers: data/dog.json "loose".
# BITE (#770, data/dog.json "bite"): while it is at_player it has hold of you (slow) and bites a leg every `every` seconds
#          (PlayerHealth.bitten; 0 in both zones is the usual knock-out). The hold ends the moment you are out of reach: up a
#          ladder or a ledge, a sausage, a thrown thing that hits it (struck(): it retreats `stoneBackOff` seconds), the cuffs,
#          its tiring. It never bites a man being cuffed, cuffed, or frozen (knock-out, pause). A cuffed man (#957) it may smell
#          and bark at, but it does not send the guards to him, and a free man near enough to notice comes before him.
# SAUSAGE (#324): lure(pos) lets it off the lead: "sausage" (runs there over the walkable mesh and eats, `sausageDistract` seconds,
#          deaf and nose-blind to you) -> "return" (trots back) -> heel.
# THE NOSE: smell is a radius that depends on how you carry yourself (data/dog.json "smell": crouched and still 6 m, creeping crouched
# 9 m, standing or walking 14 m, running 18 m). A wall does not stop it, it only thins it: x0.6 of the radius per wall, two walls at most.
# THE EARS: your stealth_noise against its threshold (`hearRunning`, 35 m) through the same ear maths as the guard (guard_sense.gd),
# cut by up to two walls.
# THE BODY: a small box (data/dog.json "body") on physics layer 3 that only the player's body looks at: you cannot walk through the dog,
# but the guard, his path, his rays and the lamps never see it.
# THE NOISE BAR (noise_bar.gd): while the player sneaks every sniff tells it where this dog's ears are and whether it smells or
# hears you; while he stands, walks or runs only a sniff that really hears him does (#1284), with no extra rays.
# REACH (`reachUp`): your eyes 3 m or more above its feet (up a wagon, on a roof): it cannot reach you; it still barks, but it cannot
# lead the guard to you, only to itself.
# MULTIPLAYER: only the host thinks (is_authority(), the same rule as guard_brain.gd); on a client the dog is a puppet that stands
# where it was put (the lead and the model are drawn every frame). A guest (#913) is a stand-in (net_guards.gd) that answers like a
# player: stealth numbers, cuffs, ladder_active, and a "Health" that sends the hold and the bites to his machine. No networking code here.
# Test: test/dog_test.gd drives tick(dt, players) by hand. Which guards have a dog: Depot6Guards (roll()).
class_name DogBrain
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const WallCount := preload("res://scripts/wall_count.gd")
const Sense := preload("res://scripts/npc/guard_sense.gd")
const Steps := preload("res://scripts/stealth_sense.gd")
const Sound := preload("res://scripts/npc/dog_sound.gd")
const G := preload("res://scripts/npc/guard_gfx.gd")
const NavReady := preload("res://scripts/npc/nav_ready.gd")

signal state_changed(old_state: String, new_state: String)
signal barked(pos: Vector3)
signal reached_player(player: Node)   # loose and a lunge from him: once per time it is let go
signal bit(player: Node)              # one bite (#770)

const WORLD_MASK := 1
const DOG_LAYER := 3     # the dog's own body: the player's mask has this bit, nothing else does (guard, rays, lamps, navmesh bake)
const CUFFED_LAST := 1000.0   # added to a cuffed man's distance, so any free one is picked first
const SNAP_MAX := 1.5   # metres: how far the walkable mesh may be from the heel point and still be believed

var guard: GuardPatrol
var cfg: Dictionary
var model: DogModel
var state := "heel"
var age := 0.0
var noticed := 0.0            # seconds the nose or ears have kept finding someone
var best: Dictionary = {}     # the nearest player found at the last sniff: see perceive()
var barks := 0                # how many barks it has barked (the test reads it)
var reports := 0              # how many times it sent a guard to check
var last_report_pos := Vector3.ZERO
var speed_now := 0.0          # m/s it is moving at
var peace: Dictionary = {}    # player instance id -> seconds left in which the dog pays him no attention (#241, after a cuffing)
var post := Vector3.INF       # chained to a peg here instead of walking at heel (#863, car park); INF = at heel, as on the depot
var chain := 0.0              # metres of chain from the peg
var post_yaw := 0.0           # the way it lies at the peg
var stray := false            # nobody's dog (#858, PGR): `post` is its lair, no lead is drawn and a lure may take it any distance
var lure_pos := Vector3.ZERO  # where the sausage it goes for lies (#324)
var quarry: Node3D            # who it was let go after (#769)
var at_player := false        # loose and holding at biting distance
var path_queries := 0         # walkable-mesh path queries made (the test reads it)
var bites := 0                # bites it has landed (the test reads it)
var _gripped: Node            # the Health node of whom it has hold of (#770)
var _bite_in := 0.0           # seconds till it can bite again
var _lunge := 0.0             # seconds of the lunge pose left
var _back := 0.0              # seconds it still keeps off after being hit

var _t := 0.0                 # seconds in this state
var _lost_t := 0.0            # seconds since it last found you
var _sense_acc := 0.0
var _bark_in := 0.0
var _report_in := 0.0
var _fit_t := 0.0             # seconds barked in this fit
var _target_pos := Vector3.ZERO
var _target_reach := true
var _has_target := false
var _target_who: Node         # whose smell or noise it is at (a cuffed man: barking only, no summons, #957)
var _nav_ok := false           # the walkable mesh has answered (#791): until then it stands still and asks it nothing
var _leash: MeshInstance3D
var body: AnimatableBody3D    # what you bump into
var _anchor_local := Vector3(0.3, 0.95, -0.05)
var _rest := 0.0              # seconds in which it cannot be let go (tired, or just had a sausage)
var _contact := false         # loose: it knows where he is right now
var _blind := 0.0             # loose: seconds without contact
var _look_in := 0.0
var _crumb_in := 0.0
var _crumbs: Array[Vector3] = []   # loose: the scent trail, his positions since it lost sight of him
var _seen_pos := Vector3.ZERO      # loose: where it last had him
var _waiting := false              # loose: it cannot get any nearer (door, height, end of the trail)
var _told := false                 # reached_player already sent this time
var _pace := 0.0                   # loose: m/s it is building up to

## Rolls whether a guard has a dog tonight (dogChance). chance 0 never, 1 always.
static func roll(chance: float, rng: RandomNumberGenerator) -> bool:
	return chance > 0.0 and rng.randf() < chance

## Gives `g` a dog (a child node named "Dog"). Call after g is in the tree.
static func attach(g: GuardPatrol) -> DogBrain:
	var d := DogBrain.new()
	d.name = "Dog"
	d.guard = g
	g.add_child(d)
	return d

## Single-player counts as the host.
func is_authority() -> bool:
	return not multiplayer.has_multiplayer_peer() or multiplayer.is_server()

func _ready() -> void:
	if guard == null:
		guard = get_parent() as GuardPatrol
	cfg = (GameData.load_data("dog")["DOG"] as Dictionary).duplicate()
	top_level = true   # it walks by itself: the guard's turns do not swing it round
	add_to_group("dog")
	model = DogModel.new()
	model.name = "Model"
	add_child(model)
	_build_body()
	_leash = G.box(0.014, 0.014, 1.0, Palette.GUARD_BELT)
	_leash.name = "Lead"
	_leash.top_level = true
	_leash.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # placed in _process (#701)
	add_child(_leash)
	var v := GuardVariants.get_variant(guard.variant)
	_anchor_local = Vector3(float((v.torso as Array)[0]) / 2.0 + 0.012, float(v.hipY) + 0.05, -0.05)   # the belt, on his right
	set_physics_process(is_authority())
	global_position = _heel_point()
	rotation.y = guard.rotation.y
	reset_physics_interpolation()

# A box you cannot walk through. Layer 3 only, mask 0: the guard (mask 1) and every ray (mask 1) pass through it, so it can neither block
# his path nor snag on its own lead; the player's body adds layer 3 to its mask (player.gd).
func _build_body() -> void:
	var size: Array = cfg["body"]
	body = AnimatableBody3D.new()
	body.name = "Body"
	body.collision_layer = 1 << (DOG_LAYER - 1)
	body.collision_mask = 0
	body.top_level = true          # placed by _sync_body() every frame: a body moved only through a moving parent kept its first spot
	body.sync_to_physics = true    # a kinematic body the physics server follows, so the player is pushed out of it, not through it
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(float(size[0]), float(size[1]), float(size[2]))
	col.shape = box
	col.position = Vector3(0.0, float(size[1]) / 2.0, 0.0)
	body.add_child(col)
	add_child(body)

func _physics_process(dt: float) -> void:
	tick(dt, GuardBrain.senseable(get_tree()))

func _process(_dt: float) -> void:
	_sync_body()
	_draw_leash()

## The dog and its lead are not drawn beyond `end` metres (#594). Call after the dog is in the tree.
func set_draw_range(end: float, margin: float) -> void:
	model.set_draw_range(end, margin)
	_leash.visibility_range_end = end
	_leash.visibility_range_end_margin = margin

# The body goes where the dog is (also on a client, where the dog is only put).
func _sync_body() -> void:
	if body != null and is_inside_tree():
		body.global_transform = Transform3D(Basis(Vector3.UP, rotation.y), global_position)

# ---------------------------------------------------------------------------------------------------------
# One step of thinking and moving. `players`: Node3D with stealth_noise (0..1), and optionally head_world_position().

func tick(dt: float, players: Array) -> void:
	age += dt
	_t += dt
	for id in peace.keys():
		peace[id] = float(peace[id]) - dt
		if float(peace[id]) <= 0.0:
			peace.erase(id)
	_rest = maxf(0.0, _rest - dt)
	_bite_in = maxf(0.0, _bite_in - dt)
	_lunge = maxf(0.0, _lunge - dt)
	_sense_acc += dt
	if _sense_acc >= float(cfg["senseEvery"]):
		_sense(_sense_acc, players)
		_sense_acc = 0.0
	match state:
		"heel":
			if noticed >= float(cfg["noticeTime"]):
				_enter_alert()
		"alert":
			_act_alert()
		"bark":
			_act_bark(dt)
		"calm":
			if _t >= float(cfg["calmFor"]):
				_set_state("heel")
		"sausage":
			if _t >= float(cfg["sausageDistract"]):
				_set_state("return")
		"loose":
			_act_loose(dt)
	_move(dt)
	if state == "loose":
		_act_bite()
	_sync_body()
	_animate()

func _set_state(s: String) -> void:
	if s == state:
		return
	var old := state
	state = s
	_t = 0.0
	state_changed.emit(old, s)

## A sausage has landed at `pos` (thrown_sausage.gd): off the lead and after it. False on a client (the host's dog decides).
func lure(pos: Vector3) -> bool:
	if not is_authority():
		return false
	if post.is_finite() and not stray and state != "loose" and Vector2(pos.x - post.x, pos.z - post.z).length() > chain:
		return false   # a sausage beyond its chain (#863)
	lure_pos = pos
	_rest = float((cfg["loose"] as Dictionary)["restSeconds"])   # a fed dog is not sent after you again at once (#769)
	_forget_quarry()
	noticed = 0.0
	best = {}
	_has_target = false
	_set_state("sausage")
	_t = 0.0   # a second sausage starts the meal again
	return true

## Off the lead: let go after somebody, after a sausage, or on the way back.
func is_off_lead() -> bool:
	return state == "loose" or state == "sausage" or state == "return"

# ---- let go (#769) -------------------------------------------------------------------------------------------------

## His guard lets it off the lead after `p`. False: a client, at a sausage, already loose, tired, or `p` is left alone after a catch.
func let_go(p: Node3D) -> bool:
	if not is_authority() or p == null or not is_instance_valid(p) or state == "loose" or state == "sausage":
		return false
	if _rest > 0.0 or peace.has(p.get_instance_id()) or _done_with(p) or _gone(p):
		return false
	_forget_quarry()
	quarry = p
	noticed = 0.0
	best = {}
	_told = false
	_target_who = p
	_pace = speed_now
	_blind = 0.0
	_look_in = 0.0
	_bark_in = 0.0
	_report_in = 0.0
	_seen_pos = p.global_position
	_contact = true   # its man points at him
	_set_state("loose")
	return true

## The guard has given up: a loose dog comes back (one at a sausage finishes it first).
func call_back() -> void:
	if state == "loose":
		_end_loose(false)

func _end_loose(tired: bool) -> void:
	if tired:
		_rest = float((cfg["loose"] as Dictionary)["restSeconds"])
	_forget_quarry()
	_set_state("return")

func _forget_quarry() -> void:
	quarry = null
	at_player = false
	_contact = false
	_waiting = false
	_has_target = false
	_crumbs.clear()
	_release()
	_back = 0.0
	_lunge = 0.0

func _act_loose(dt: float) -> void:
	var c: Dictionary = cfg["loose"]
	if quarry == null or not is_instance_valid(quarry) or _done_with(quarry) or _gone(quarry):
		_end_loose(false)
		return
	_look_in -= dt
	if _look_in <= 0.0:
		_look_in = 0.1
		_look()
	_blind = 0.0 if _contact else _blind + dt
	if _blind >= float(c["giveUpSeconds"]):
		_end_loose(false)
		return
	if _t >= float(c["tireSeconds"]):
		_end_loose(true)
		return
	if _contact:
		_seen_pos = quarry.global_position
		_crumbs.clear()
	elif _blind <= float(c["scentSeconds"]):   # the trail: where he goes now, a few seconds more
		_crumb_in -= dt
		if _crumb_in <= 0.0:
			_crumb_in = float(c["crumbEvery"])
			_crumbs.append(quarry.global_position)
	_bark_in -= dt
	_report_in -= dt
	if _bark_in <= 0.0:
		_bark_out()

# Has it got him? A clear line within sightRange; stopped short of him, the nose will do (he is up there, behind that door).
func _look() -> void:
	var feet := quarry.global_position
	var head := global_position + Vector3(0.0, 0.55, 0.0)
	var sees := false
	if global_position.distance_to(feet) <= float((cfg["loose"] as Dictionary)["sightRange"]):
		var top: Vector3 = quarry.call("head_world_position") if quarry.has_method("head_world_position") else feet + Vector3(0.0, float(cfg["eyeHeight"]), 0.0)
		sees = _clear(head, feet.lerp(top, 0.6)) or _clear(head, top)
	_contact = sees or (_waiting and bool(perceive(quarry)["smell"]))
	_has_target = _contact
	if _contact:
		_target_pos = feet
		_target_reach = absf(feet.y - global_position.y) < float(cfg["reachUp"])

# Nobody's body is a wall: a friend's stand-in may be behind the host's (#913).
func _ear_exclude(p: Node3D) -> Array[RID]:
	var ex := _bodies()
	if p is CollisionObject3D:
		ex.append((p as CollisionObject3D).get_rid())
	return ex

# Nothing solid (walls, a shut door, a roof edge) between the two points; players are not in the way.
func _clear(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK)
	q.exclude = _bodies()
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _bodies() -> Array[RID]:
	var ex: Array[RID] = [guard.get_rid()]
	for p in get_tree().get_nodes_in_group("player"):
		if p is CollisionObject3D:
			ex.append((p as CollisionObject3D).get_rid())
	return ex

# ---- the bite (#770) ------------------------------------------------------------------------------------------------

# At him: keeps hold, and bites when its interval is up. Anything that keeps its teeth off him ends the hold.
func _act_bite() -> void:
	var health: Node = null
	if at_player and quarry.can_process() and not bool(_prop(quarry, "frozen", false)):   # frozen: a guest's paused screen
		health = quarry.get_node_or_null("Health")
	var cuffs: Variant = quarry.get("cuffs") if health != null else null
	if health == null or (cuffs != null and bool(cuffs.grabbed)):
		_release()
		return
	var c: Dictionary = cfg["bite"]
	if _gripped != health:
		_release()
		_gripped = health
	health.call("held", self, float(c["slow"]))
	if _bite_in > 0.0:
		return
	_bite_in = float(c["every"])
	_lunge = float(c["lungeSeconds"])
	bites += 1
	health.call("bitten", float(c["legHp"]), String(c["caption"]))
	_voice("growl", float(c["growlVolume"]))
	for g in get_tree().get_nodes_in_group("guard"):   # the struggle carries like a bark
		var brain := (g as Node).get_node_or_null("Brain")
		if brain != null and brain.has_method("hear_point"):
			brain.call("hear_point", global_position, float(c["noise"]))
	bit.emit(quarry)

# Heard here, and by the friends of a joint raid (net_guards.gd passes it on, #914).
func _voice(sound: String, volume: float) -> void:
	Sound.play_on(self, sound, volume, float(cfg["unitSize"]))
	get_tree().call_group(GuardBrain.HEARERS_GROUP, "dog_voiced", guard, sound, volume)

func _release() -> void:
	if _gripped != null and is_instance_valid(_gripped):
		_gripped.call("let_loose", self)
	_gripped = null

func _exit_tree() -> void:
	_release()

# Cuffed (the guard has him) or frozen for good (knocked out): the dog is done with him.
static func _done_with(p: Node) -> bool:
	var cuffs: Variant = p.get("cuffs")
	return (cuffs != null and bool(cuffs.cuffed)) or p.process_mode == Node.PROCESS_MODE_DISABLED

# A friend's stand-in gone silent or out of the room: nobody there to run at (#913).
static func _gone(p: Node) -> bool:
	return p.has_method("is_sensed") and not p.call("is_sensed")

# On a ladder or pulling himself up a ledge: out of its teeth, however low he still is.
static func _climbing(p: Node) -> bool:
	return bool(_prop(p, "ladder_active", false)) or bool(_nested(p, "_ledge", "active", false))

## A thrown stone, can or bottle has hit it (thrown_stone.gd): a yelp, and it keeps off for a while. False unless loose.
func struck() -> bool:
	if not is_authority() or state != "loose":
		return false
	var c: Dictionary = cfg["bite"]
	_back = float(c["stoneBackOff"])
	_bite_in = 0.0
	_lunge = 0.0
	at_player = false
	_waiting = false
	_pace = 0.0
	_release()
	_voice("yelp", float(c["yelpVolume"]))
	return true

# Scrambles off to `backOffDistance` and stands there facing him.
func _retreat(dt: float, here: Vector3, feet: Vector3, near: float) -> void:
	var c: Dictionary = cfg["bite"]
	at_player = false
	var away := Vector3(here.x - feet.x, 0.0, here.z - feet.z)
	away = away.normalized() if away.length() > 0.05 else global_basis.z
	var step := 0.0
	if near < float(c["backOffDistance"]):
		var next := here
		for p in _path(here, feet + away * float(c["backOffDistance"])):
			next = p
			if Vector2(p.x - here.x, p.z - here.z).length() > 0.1:
				break
		var to := Vector3(next.x - here.x, 0.0, next.z - here.z)
		step = minf(to.length(), float(c["backOffSpeed"]) * dt)
		var nose := here + Vector3(0.0, 0.45, 0.0)
		if to.length() > 0.05 and _clear(nose, nose + to.normalized() * (step + float((cfg["body"] as Array)[2]) / 2.0)):
			here += to.normalized() * step
		else:
			step = 0.0
	_face(Vector3(feet.x - here.x, 0.0, feet.z - here.z), dt)
	global_position = _on_floor(here, dt)
	speed_now = step / dt if dt > 0.0 else 0.0

# Runs after him (or along his trail) over the walkable mesh, up to a lunge away. Never through a shut door.
func _run_loose(dt: float) -> void:
	var c: Dictionary = cfg["loose"]
	if quarry == null or not is_instance_valid(quarry):
		return
	var here := global_position
	var feet := quarry.global_position
	var stop := float(c["stopDistance"])
	var level := absf(feet.y - here.y) <= float(c["biteHeight"])
	var near := Vector2(feet.x - here.x, feet.z - here.z).length()
	if _back > 0.0:
		_back -= dt
		_retreat(dt, here, feet, near)
		return
	at_player = not _climbing(quarry) and level and near <= stop + (0.6 if at_player else 0.2) and _clear(here + Vector3(0.0, 0.55, 0.0), feet + Vector3(0.0, 0.8, 0.0))
	if at_player:
		if not _told:
			_told = true
			reached_player.emit(quarry)
		if near <= stop + 0.01:   # there: hold, facing him (the pace is kept: a step away and it is on him again)
			_waiting = false
			speed_now = 0.0
			_face(Vector3(feet.x - here.x, 0.0, feet.z - here.z), dt)
			return
	while not _crumbs.is_empty() and Vector2(_crumbs[0].x - here.x, _crumbs[0].z - here.z).length() < 0.6:
		_crumbs.pop_front()
	var goal := feet if _contact else (_crumbs[0] if not _crumbs.is_empty() else _seen_pos)
	var path := _path(here, goal)
	var next := here
	for p in path:
		next = p
		if Vector2(p.x - here.x, p.z - here.z).length() > 0.1:   # no corner cutting: at this speed a skipped corner is a wall
			break
	var to := Vector3(next.x - here.x, 0.0, next.z - here.z)
	_pace = move_toward(_pace, float(c["runSpeed"]), float(c["accel"]) * dt)
	var step := minf(to.length(), _pace * dt)
	if level and (_contact or at_player):
		step = minf(step, maxf(0.0, near - stop))   # it does not run into him
	var moving := step > 0.001 and to.length() > 0.05
	if moving:
		var dir := to.normalized()
		# the mesh runs through every doorway (depot6_doors.gd), so a shut leaf is only found by looking
		var nose := here + Vector3(0.0, 0.45, 0.0)
		moving = _clear(nose, nose + dir * minf(step + float((cfg["body"] as Array)[2]) / 2.0, to.length()))
		if moving:
			here += dir * step
			_face(to, dt)
	if moving:
		_waiting = false
	else:
		_waiting = true
		step = 0.0
		_pace = 0.0
		if not _crumbs.is_empty():
			_crumbs.pop_front()   # as near to this one as it gets
		_face(Vector3(feet.x - here.x, 0.0, feet.z - here.z) if _contact else Vector3.ZERO, dt)
	global_position = _on_floor(here, dt)
	speed_now = step / dt if dt > 0.0 else 0.0

func _face(dir: Vector3, dt: float) -> void:
	if Vector2(dir.x, dir.z).length() < 0.05:
		return
	rotation.y += clampf(angle_difference(rotation.y, atan2(-dir.x, -dir.z)), -float(cfg["turnRate"]) * dt, float(cfg["turnRate"]) * dt)

# ---- the nose and the ears -------------------------------------------------------------------------------------

func _sense(sdt: float, players: Array) -> void:
	best = {}
	var listening := age >= float(cfg["arrivalGrace"]) and state != "calm" and not is_off_lead()
	var near := INF
	for p in players:
		if not (p is Node3D) or not is_instance_valid(p) or _gone(p):
			continue
		var bar := (p as Node).get_node_or_null("NoiseBar")   # the sneaking player's noise bar (noise_bar.gd), if he has one
		var shows := bar != null and bar.has_method("set_dog")
		var feed := shows and bool(bar.call("wants_dog"))
		var heeds := listening and not peace.has((p as Object).get_instance_id())
		if not heeds and not feed:
			if shows:
				bar.call("clear_dog", get_instance_id())
			continue
		var r := perceive(p as Node3D, feed)
		if feed:
			_feed_bar(bar, r, heeds)
		elif shows:   # not sneaking: on the bar only while it really hears him (#1284)
			if bool(r["hear"]) and bar.has_method("wants_heard_dog") and bool(bar.call("wants_heard_dog")):
				_feed_bar(bar, r, true)
			else:
				bar.call("clear_dog", get_instance_id())
		if heeds and (bool(r["smell"]) or bool(r["hear"])):
			# the nearest, but any free man before a cuffed one (#957)
			var rank := float(r["dist"]) + (CUFFED_LAST if GuardBrain.is_cuffed(p) else 0.0)
			if rank < near:
				near = rank
				best = r
	if not listening:
		noticed = 0.0
		return
	if best.is_empty():
		noticed = maxf(0.0, noticed - sdt)
		_lost_t += sdt
		return
	noticed += sdt
	_lost_t = 0.0
	_target_pos = best["pos"]
	_target_reach = bool(best["reach"])
	_target_who = best["player"]
	_has_target = true

## The guards are done with `p` for `seconds`, so is the dog: it forgets him and stops barking at him (GuardBrain.grant_peace).
func leave_alone(p: Node, seconds: float) -> void:
	peace[p.get_instance_id()] = seconds
	if best.is_empty() or best.get("player") == p:
		best = {}
		noticed = 0.0
		_has_target = false
		if state == "alert" or state == "bark":
			_set_state("heel")
	if state == "loose" and quarry == p:   # caught: the dog is called off
		_end_loose(false)

# Tells a player's noise bar where this dog's ears are (the noise level it needs to hear you from here) and what it finds of you now.
func _feed_bar(bar: Node, r: Dictionary, listening: bool) -> void:
	var hears := listening and bool(r["hear"])
	if float(r["dist"]) > float(cfg["hudRange"]) and not hears:
		bar.call("clear_dog", get_instance_id())
		return
	var need := float(r["need"])
	if need > 100.0 and not hears:
		need = Steps.noise_limit() + 1.0   # past the full bar only while it really hears you, as for the guard (#1254)
	bar.call("set_dog", get_instance_id(), float(r["dist"]), {
		"noise": minf(Steps.noise_limit() + 1.0, need),
		"smell": listening and bool(r["smell"]),
		"hear": hears,
		"deaf": not listening,
	})

## How far the dog smells you in the open right now, by how you carry yourself (data/dog.json "smell"): running or sliding is the
## farthest, standing or walking next, creeping crouched less, crouched and still the least.
func smell_radius_for(p: Node3D) -> float:
	var s: Dictionary = cfg["smell"]
	var noise := float(_prop(p, "stealth_noise", 0.0))
	var stance := String(_prop(p, "stealth_stance", String(_nested(p, "stealth", "stance", "stand"))))
	var move := String(_prop(p, "stealth_move", String(_nested(p, "stealth", "move", "walk" if noise > 0.05 else "still"))))
	if move == "run" or move == "slide":
		return float(s["running"])
	if stance == "crouch":
		return float(s["stillCrouched"] if move == "still" else s["crouchMoving"])
	return float(s["standing"])

## What the dog finds of one player right now: {player, pos (his feet), dist (metres on the ground), smell, hear, margin (hearing),
## reach (can the dog get at him), walls (0..2 between its ears and you), smell_radius (after the walls), need (the noise level 1..100+
## at which it would just hear you from here: the tick on the noise bar)}. Pure numbers (GuardSense) plus at most two rays; it does not
## change the dog. `with_tick`: also count the walls when you are inside hudRange, so `need` is right even when nothing is found.
func perceive(p: Node3D, with_tick := false) -> Dictionary:
	var feet := p.global_position
	var me := global_position
	var flat := Vector2(feet.x - me.x, feet.z - me.z).length()
	var ears := me + Vector3(0.0, 0.4, 0.0)
	var chest := feet + Vector3(0.0, 1.0, 0.0)
	var dist := ears.distance_to(chest)
	var noise := float(_prop(p, "stealth_noise", 0.0))
	var thr := Sense.hear_threshold(float(cfg["hearRunning"]))
	var margin := Sense.hearing_margin(noise * 100.0, dist, thr)
	var base_r := smell_radius_for(p)
	var walls := 0
	# rays only when something could be found (loud enough in the open, or inside the nose's open-air radius) or the bar asks
	if margin >= 1.0 or flat < base_r or (with_tick and flat <= float(cfg["hudRange"])):
		walls = _walls(ears, chest, p)
	var smell_r := base_r * pow(float((cfg["smell"] as Dictionary)["wallFactor"]), mini(walls, int((cfg["smell"] as Dictionary)["wallsMax"])))
	var muffle := Sense.wall_muffle(walls)
	var corner := float(GameData.load_data("guard_brain")["BRAIN"]["cornerHearing"])  # the post's ears, #1024
	# round a corner through an open doorway it hears as the guard does (the player's test); its nose still counts walls
	if walls > 0 and (with_tick or margin * corner >= 1.0) and WallCount.round_corner(get_world_3d().direct_space_state,
			ears, chest, _ear_exclude(p), WallCount.openings_here(get_tree())):
		muffle = corner
	if walls > 0:
		margin = Sense.hearing_margin(noise * 100.0, dist, thr, muffle)
	var eyes_y := (p.call("head_world_position") as Vector3).y if p.has_method("head_world_position") else feet.y + float(cfg["eyeHeight"])
	return {"player": p, "pos": feet, "dist": flat, "smell": flat < smell_r, "hear": margin >= 1.0, "margin": margin,
		"reach": eyes_y - me.y < float(cfg["reachUp"]), "walls": walls, "smell_radius": smell_r,
		"need": Sense.noise_needed(dist, thr, muffle)}

## Can the dog get at this player? False when his eyes are `reachUp` or more above its feet.
func can_reach(p: Node3D) -> bool:
	return bool(perceive(p)["reach"])

# How many walls (2 at most count) are between its ears and you.
func _walls(from: Vector3, to: Vector3, p: Node3D) -> int:
	var space := get_world_3d().direct_space_state
	var origin := from
	var dir := (to - from).normalized()
	var n := 0
	var ex := _ear_exclude(p)
	for i in 2:
		var q := PhysicsRayQueryParameters3D.create(origin, to, WORLD_MASK)
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		n += 1
		origin = (hit["position"] as Vector3) + dir * 0.2
	return n

static func _prop(o: Object, name_: String, default: Variant) -> Variant:
	var v: Variant = o.get(name_)
	return default if v == null else v

# o.<prop>.<sub> when it exists (the real player: p.stealth.stance), else the default (a fake player in tests has none).
static func _nested(o: Object, prop: String, sub: String, default: Variant) -> Variant:
	var inner: Variant = o.get(prop)
	if inner == null or not (inner is Object):
		return default
	var v: Variant = (inner as Object).get(sub)
	return default if v == null else v

# ---- the states ----------------------------------------------------------------------------------------------

func _enter_alert() -> void:
	_set_state("alert")
	_voice("whine", float(cfg["whineVolume"]))

func _act_alert() -> void:
	if _lost_t >= float(cfg["loseAfter"]):
		_end_fit(false)
	elif _t >= float(cfg["alertFor"]):
		_set_state("bark")
		_fit_t = 0.0
		_bark_in = 0.0
		_report_in = 0.0

func _act_bark(dt: float) -> void:
	_fit_t += dt
	if _lost_t >= float(cfg["loseAfter"]):
		_end_fit(false)
		return
	if _fit_t >= float(cfg["barkFor"]):
		_end_fit(true)
		return
	_bark_in -= dt
	_report_in -= dt
	if _bark_in <= 0.0:
		_bark_out()

# One bark; every `reportEvery` of them tells the guards.
func _bark_out() -> void:
	_bark_in = float(cfg["barkEvery"])
	barks += 1
	_voice("bark", float(cfg["barkVolume"]))
	barked.emit(global_position)
	if _report_in <= 0.0:
		_report_in = float(cfg["reportEvery"])
		if _target_who == null or not is_instance_valid(_target_who) or not GuardBrain.is_cuffed(_target_who):
			_report()

func _end_fit(tired: bool) -> void:
	noticed = 0.0
	_has_target = false
	_set_state("calm" if tired else "heel")

# Tells the guards. His own one is sent to what the dog barks at (where you are if it can reach you, else where it stands, so he
# comes and finds you himself); the others just hear a bark at the dog (an ordinary noise). Each guard decides by his own ears.
func _report() -> int:
	var turned := 0
	var loud := float(cfg["barkLoudness"])
	var at := global_position
	var look := _target_pos if (_has_target and _target_reach) else at
	last_report_pos = look
	for g in get_tree().get_nodes_in_group("guard"):
		var brain := (g as Node).get_node_or_null("Brain")
		if brain == null or not brain.has_method("hear_point"):
			continue
		var heard: bool = bool(brain.call("hear_point", look, loud, at)) if g == guard else bool(brain.call("hear_point", at, loud))
		if heard:
			turned += 1
	reports += 1
	return turned

# ---- walking at heel ---------------------------------------------------------------------------------------------

# Behind him and to his right, where the lead is tied on, so the pair reads as one unit.
func _heel_point() -> Vector3:
	if post.is_finite():
		return post
	var b := guard.global_basis
	return guard.global_position + b.x * float(cfg["sideOffset"]) + b.z * float(cfg["followDistance"])

func _move(dt: float) -> void:
	if not _nav_ok:
		_nav_ok = NavReady.ready(self)
		if not _nav_ok:
			speed_now = 0.0
			return
	if state == "loose":
		_run_loose(dt)
		return
	if is_off_lead():
		_run_free(dt)
		return
	var gpos := post if post.is_finite() else guard.global_position   # what it is tied to
	var want := _heel_point()
	var straining := (state == "alert" or state == "bark") and _has_target and _target_reach
	if straining:   # pulls toward what it smells, as far as the lead lets it
		var d := Vector3(_target_pos.x - gpos.x, 0.0, _target_pos.z - gpos.z)
		if d.length() > 0.5:
			want = gpos + d.normalized() * _lead_length() * float(cfg["pullFraction"])
	want = _on_the_lead(want, gpos)
	want = _on_the_mesh(want)
	var here := global_position
	var to := Vector3(want.x - here.x, 0.0, want.z - here.z)
	var dist := to.length()
	var spd := minf(float(cfg["catchUpSpeed"]), maxf(float(cfg["walkSpeed"]), dist * 6.0))
	var step := minf(dist, spd * dt)
	var moved := Vector3.ZERO
	if dist > 0.001 and dt > 0.0:
		moved = to / dist * step
	global_position = _on_the_lead(Vector3(here.x + moved.x, lerpf(here.y, gpos.y, minf(1.0, 12.0 * dt)), here.z + moved.z), gpos)   # the lead is a hard limit
	# The legs follow what the body really did: a running guard's lead drags it much faster than its own heel step.
	var went := Vector2(global_position.x - here.x, global_position.z - here.z).length()
	speed_now = lerpf(speed_now, went / dt if dt > 0.0 else 0.0, minf(1.0, 10.0 * dt))
	# which way it looks: at what it smells; else the way it walks; else the way he looks
	var yaw := post_yaw if post.is_finite() else guard.rotation.y
	if (state == "alert" or state == "bark") and _has_target:
		var l := Vector3(_target_pos.x - here.x, 0.0, _target_pos.z - here.z)
		if l.length() > 0.2:
			yaw = atan2(-l.x, -l.z)
	elif moved.length() > 0.002:
		yaw = atan2(-moved.x, -moved.z)
	rotation.y += clampf(angle_difference(rotation.y, yaw), -float(cfg["turnRate"]) * dt, float(cfg["turnRate"]) * dt)

# Off the lead: along the walkable mesh to the sausage, or back to heel; the feet stay on whatever floor is under them.
func _run_free(dt: float) -> void:
	var back := state == "return"
	var goal := _heel_point() if back else lure_pos
	var here := global_position
	var next := goal
	var path := _path(here, goal)
	for p in path:
		if Vector2(p.x - here.x, p.z - here.z).length() > 0.3:
			next = p
			break
	if not path.is_empty():   # a sausage off the mesh (on a crate, a roof): as near as the dog can get
		goal = path[path.size() - 1]
	var left := Vector2(goal.x - here.x, goal.z - here.z).length()
	var to := Vector3(next.x - here.x, 0.0, next.z - here.z)
	var step := 0.0
	if left > (0.1 if back else 0.35) and to.length() > 0.001:
		step = minf(to.length(), float(cfg["returnSpeed" if back else "sausageSpeed"]) * dt)
		here += to.normalized() * step
		rotation.y += clampf(angle_difference(rotation.y, atan2(-to.x, -to.z)), -float(cfg["turnRate"]) * dt, float(cfg["turnRate"]) * dt)
	elif back:
		_set_state("heel")
	global_position = _on_floor(here, dt)
	speed_now = lerpf(speed_now, step / dt if dt > 0.0 else 0.0, minf(1.0, 10.0 * dt))

# Over the walkable mesh, which has answered already (_move asks NavReady first). Empty without a map.
func _path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var map := get_world_3d().navigation_map
	if not map.is_valid():
		return PackedVector3Array()
	path_queries += 1
	return Depot6Nav.path_on(map, from, to)

# The feet stay on whatever floor is under them.
func _on_floor(here: Vector3, dt: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(here + Vector3.UP * 0.6, here + Vector3.DOWN * 3.0, WORLD_MASK)
	q.exclude = _bodies()
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		here.y = lerpf(here.y, (hit["position"] as Vector3).y, minf(1.0, 12.0 * dt))
	return here

func _lead_length() -> float:
	return chain if post.is_finite() else float(cfg["leashMax"])

# The lead is `leashMax` (the chain: `chain`) long and no more, measured on the ground from what it is tied to.
func _on_the_lead(p: Vector3, gpos: Vector3) -> Vector3:
	var d := Vector3(p.x - gpos.x, 0.0, p.z - gpos.z)
	var m := _lead_length()
	if d.length() > m:
		d = d.normalized() * m
	return Vector3(gpos.x + d.x, p.y, gpos.z + d.z)

# The nearest walkable spot (a heel point inside a wall slides out onto the floor); no mesh nearby = left as it is.
func _on_the_mesh(p: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	if not map.is_valid():
		return p
	var c := NavigationServer3D.map_get_closest_point(map, p)
	if Vector2(c.x - p.x, c.z - p.z).length() > SNAP_MAX:
		return p
	return Vector3(c.x, p.y, c.z)

func _animate() -> void:
	var m := "idle"
	var moving := speed_now > float(GameData.load_data("dog")["MODEL"]["moveSpeed"])
	match state:
		"alert":
			m = "walk" if moving else "sniff"
		"bark":
			m = "walk" if speed_now > 1.0 else "bark"
		"sausage" when not moving:
			m = "sniff"
		"loose":
			m = "bite" if _lunge > 0.0 else ("snarl" if at_player else ("run" if moving else "bark"))
		_:
			if moving:
				m = "run" if speed_now > float(GameData.load_data("dog")["MODEL"]["runSpeed"]) else "walk"
	if post.is_finite() and (state == "heel" or state == "calm") and not moving:
		m = "lie"
	model.play(m)
	model.speed_scale = clampf(speed_now / float(cfg["walkSpeed"]), 0.6, 2.0) if m == "walk" else 1.0
	if m == "run":
		model.speed_scale = clampf(speed_now / float(cfg["catchUpSpeed"]), 0.8, 1.6)   # legs keep up with the ground

# The lead: a thin dark strap from the belt ring to the collar, drawn every frame (also on a client).
func _draw_leash() -> void:
	if _leash == null or guard == null or not guard.is_inside_tree() or not is_inside_tree():
		return
	var a := post + Vector3(0.0, 0.04, 0.0) if post.is_finite() else guard.get_global_transform_interpolated() * _anchor_local
	var b := get_global_transform_interpolated() * to_local(model.collar_position())
	var length := a.distance_to(b)
	_leash.visible = not stray and length > 0.02 and (not is_off_lead() or (post.is_finite() and state == "sausage"))   # eating, it stays chained
	if _leash.visible:
		var dir := (b - a) / length
		var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
		_leash.global_transform = Transform3D(Basis.looking_at(dir, up) * Basis.from_scale(Vector3(1.0, 1.0, length)), (a + b) / 2.0)
