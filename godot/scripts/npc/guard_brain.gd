# The brain of a railway guard (#539): a child of GuardPatrol that decides what he does about the player.
# States:  patrol -> suspicious -> check | chase -> search -> return -> patrol       (+ caught: cuffing you -> return)
#          (+ join: the old man of a pair following the young one, guard_duo.gd -> chase | return)
#          (+ stagger: a bottle on the head, from any state but caught -> search)
#   patrol      GuardPatrol walks his beat (the brain only listens and looks).
#   suspicious  something half-noticed (a shape in the dark, a sound he is not sure of: margin from `suspectMargin` up): he stops,
#               turns and looks toward it. After `reactionDelay` of it being clearly there: SEEN -> chase, HEARD -> check.
#               If it does not repeat for `suspiciousFor` seconds he shrugs and goes back to his beat. Still only half there after
#               `checkAfter` seconds of it (#1092: nobody stands staring) -> check: he walks over to where he last looked, his
#               eyes and torch on the spot; at the latest after `suspiciousMaxSeconds` if it comes and goes.
#   check       walks to the place he heard or half-saw something, looks around for `checkLookSeconds`; sees you -> chase; nothing -> return.
#               Also entered by hear_point(): a noise that is not the player (a thrown stone, #323) heard by his ear maths,
#               and when a loaded scrap cart left standing is in his eye (#851, _notice_cart).
#   chase       runs at you (his run speed), re-aims every `chaseRepath`. Within `catchDistance` with a clear line -> CAUGHT.
#               `releaseDogAfter` seconds with you in sight without a break -> he lets his dog go (#769, DogBrain.let_go);
#               he calls it back when he goes back to his beat (return), and a catch calls it back through grant_peace.
#               No sight of you for `giveUpTime`, or `chaseMaxTime` of running -> search.
#   search      walks to where he saw you last and looks around (body swings `searchPan`) until `memoryTime` since he lost you.
#   return      walks back to the beat (GuardPatrol.resume_route), a bit jumpy for `alertSeconds` (hears and sees farther).
#   stagger     a bottle on the head (#758, stagger()): he stops and sways, a hand to his head, and for `seconds` sees, hears and
#               catches nobody. Then he runs to where the thrower stood at the throw and searches there, jumpy. Not again for
#               `againAfter` seconds, and in that time a bottle that breaks on him does not call him off the search either.
#               Numbers: data/guard_brain.json "stagger".
#   caught      cuffing you (CuffScene). Then your bag is taken (RaidRun.cuffed()), you stay cuffed and the raid goes on, he
#               says "Spadaj." and goes back to his beat (return). Signal `caught`.
# TOUCH (#1085): a man within arm's reach (`touchDistance`, flat, any direction, any light, nothing between) is felt and heard
# breathing. `touchTime` of game time like that and he is found out: chase (which at that range is the catch). Out of reach
# sooner: nothing happens. Meanwhile `spot` fills and the player's eye tick drops to 1, so the HUD shows it. It also covers
# walking into somebody he has not noticed: the bodies stop 0.65 m apart, inside the reach. Not for a cuffed man.
#   shakedown   Kaban or Suchar in depot 6 with you in reach outside the works, the warehouse yard and the wagon graveyard:
#               he stands, faces you and waits for money. guard_bribe.gd moves him on (#1117; `bribe` null = nobody does this).
#   join        only the old man of a pair (#1105, guard_duo.gd): he follows the young one to what he is looking into. The duo
#               walks him; he sees as usual, and sure of you he chases.
# A PAIR (#1105): `delegate` set by the duo means something HEARD or half seen is handed to the young one (_delegated): this one
# stands and looks. Plainly seen is still his own chase. Numbers per guard: data/depot6/guards.json "brain" over guard_brain.json.
# CUFFED (#957): a player in cuffs is left alone until he frees himself, and `freeGrace` seconds more. He fills neither `spot`
# nor `hear`, so he is never chased or cuffed again; a guard who sees or hears him only turns and looks (suspicious), says his
# line and goes back to the beat, at most once per `cuffedLookEvery` seconds. A noise made where he stands (the edge he rubs
# the cuffs on, a door) counts as his. Kept per player, so a free friend beside him is chased as usual.
# PEACE (#241): after a catch no guard and no dog pays THAT player any attention for CUFFED.peaceSeconds (cuffing.json): he is
# not seen, not heard, not smelled. Kept per player (instance id) in each brain and dog; grant_peace() sets them all.
# HOW HE NOTICES YOU: only numbers from the player's side (StealthSense, fed as player.stealth_visibility / stealth_noise /
# stealth_light) against his side (GuardSense: distance, angle off his gaze, walls, torch beam). Rays: one eye -> chest line of
# sight per player per look (+ the head when the chest is hidden, + up to 2 wall counts when it is blocked and he may hear you,
# + the corner test, 3 rays per doorway tried, so a sound through an open doorway round a corner is only a little dulled, #1024).
# MULTIPLAYER: only the host thinks. is_authority() = single-player or multiplayer.is_server(); on a client the brain does nothing
# and the GuardPatrol is not driven either (Depot6Guards sets that). No networking code here.
# A guest is sensed through a stand-in (#911, group STAND_IN_GROUP, kept by net_guards.gd): the same numbers and maths as the
# local player. He stays with the one he started on. His dog is let go at it as at the local player (#913). The eye tick is
# worked out for it too (#914), written on the stand-in and sent to his HUD; what is said or barked is told to HEARERS_GROUP.
# Caught (#912): the host plays the same scene's clock against it (guard walks up, cuff pose, "Spadaj.", peace for that guest only) and the guest's own
# machine does the real thing (net_guards.gd): scene, bag, cuffs. Nothing of the host's is touched.
# Test: test/guard_brain_test.gd drives tick(dt, players) by hand. Numbers: data/guard_brain.json (BRAIN), data/stealth.json.
class_name GuardBrain
extends Node

const WallCount := preload("res://scripts/wall_count.gd")
const GameData := preload("res://scripts/game_data.gd")
const Sense := preload("res://scripts/npc/guard_sense.gd")
const PlayerSense := preload("res://scripts/stealth_sense.gd")
const PixelFont := preload("res://scripts/pixel_font.gd")
const Bubble := preload("res://scripts/npc/guard_bubble.gd")
const STAND_IN_GROUP := "guard_stand_in"   # a friend in a joint raid, as the host's guards sense him
const HEARERS_GROUP := "guard_hearers"     # told of a line or a bark, to pass it on to the friends (net_guards.gd)
const TOUCH_STATES := ["patrol", "suspicious", "check", "search", "return", "join"]
const HudTicks := preload("res://scripts/npc/hud_ticks.gd")

signal state_changed(old_state: String, new_state: String)
signal caught(player: Node)

var guard: GuardPatrol
var cfg: Dictionary
var stagger_cfg: Dictionary
var state := "patrol"
var age := 0.0                 # seconds since he appeared (arrivalGrace)
var spot := 0.0                # 0..1: how sure he is he SEES you (fills at reactionDelay x fill_factor)
var hear := 0.0                # 0..1: how sure he HEARD you
var alert_left := 0.0          # seconds of being jumpy left
var best: Dictionary = {}      # the most-noticed player at the last look: see _perceive_player
var caught_count := 0
var peace: Dictionary = {}     # player instance id -> seconds left in which he does not exist for this guard
var bound: Dictionary = {}     # player instance id -> [seconds of grace left, where he stands]: cuffed or just freed (#957)
var touch: Dictionary = {}     # player instance id -> seconds of game time he has been within arm's reach (#1085)
var _looked: Dictionary = {}   # player instance id -> seconds before this guard turns to that cuffed man again
var _cuffed_look := false      # the current suspicion is about a cuffed man: he says his line when he gives it up
var tick_usec := 0             # total microseconds spent in tick() (the test measures the average)
var tick_count := 0
var delegate := Callable()     # GuardDuo's, on the old man of a pair: (pos, about) -> the young one takes it (#1105)
var view_scale := 1.0          # a man with a cigarette sees less far
var watch_hear := 1.0          # the whole depot's alarm (#1131, depot6_alertness.gd): times how far he hears, sees and
var watch_view := 1.0          # how long he chases; the two caps bound them together with being jumpy (alert_left)
var watch_chase := 1.0
var watch_hear_cap := INF
var watch_view_cap := INF
var bribe: GuardBribe          # depot 6 only (#1117): asked before a catch; null = always cuffs
var join_face := Vector3.ZERO  # "join": the spot he follows to and faces
var gawk_left := 0.0           # seconds still standing over an empty place (#1131, depot6_alertness.gd), in patrol / return
var _gawk_at := Vector3.ZERO
var _gawk_then := Vector3.ZERO  # look_round: the other side ...
var _gawk_turn := 0.0          # ... once this many seconds are left

static var debug_labels := false   # F11 in debug builds
static var _key_frame := -1        # so that one F11 press toggles once, not once per guard

var _players: Array = []
var _players_t := 0.0
var _results: Array = []
var _fed := {}                  # eye instance id -> true: the HUDs that hold my ticks
var _sense_acc := 0.0
var _sway_t := randf() * 4.0
var _state_t := 0.0
var _quiet_t := 0.0
var _stim_pos := Vector3.ZERO
var _stim_sight := false
var _target: Node3D
var _last_seen_pos := Vector3.ZERO
var _chase_seen := false
var _chase_t := 0.0
var _lost_t := 0.0
var _seen_run := 0.0            # seconds of the chase with the target in sight without a break (the dog's release)
var _repath_t := 0.0
var _check_pos := Vector3.ZERO
var _phase := "walk"           # check / search: walk | look
var _phase_t := 0.0
var _half_t := 0.0              # seconds this look he has had something only half noticed (#1092)
var _search_left := 0.0
var _base_yaw := 0.0
var _looking := false
var _look_point := Vector3.ZERO
var _beam: SpotLight3D
var _label: Label3D
var _label_t := 0.0
var _raid: Node
var _cuff: CuffScene
var _cuff_player: Node3D
var _about: Object            # the player the current suspicion / check / search is about (null: a thrown stone and such)
var _say: Label3D
var _say_left := 0.0
var smashed_on_me := Vector3.INF   # where the last bottle broke on him (set by ThrownBottle before it rings out)
var _stagger_wait := 0.0       # seconds until a bottle can stagger him again
var _thrown_from := Vector3.ZERO   # where the one who staggered him stood when he threw
var _odd_seen := Vector3.INF      # where the last abandoned cart he went to look at stood
var _cuff_is_guest := false       # the one being cuffed is a stand-in (kept: it may be gone before the scene ends)

## Gives `g` a brain (a child node named "Brain"). Call after g is in the tree.
static func attach(g: GuardPatrol) -> GuardBrain:
	var b := GuardBrain.new()
	b.name = "Brain"
	b.guard = g
	g.add_child(b)
	return b

## Single-player counts as the host.
func is_authority() -> bool:
	return not multiplayer.has_multiplayer_peer() or multiplayer.is_server()

func _ready() -> void:
	if guard == null:
		guard = get_parent() as GuardPatrol
	var data := GameData.load_data("guard_brain")
	cfg = (data["BRAIN"] as Dictionary).duplicate()
	cfg.merge(guard.brain_over, true)
	stagger_cfg = (data["stagger"] as Dictionary).duplicate()
	set_physics_process(is_authority())
	guard.waypoint_reached.connect(_on_waypoint)
	var beams := guard.model.find_children("*", "SpotLight3D", true, false)
	if not beams.is_empty():
		_beam = beams[0] as SpotLight3D
	set_process_unhandled_input(OS.is_debug_build())

func _physics_process(dt: float) -> void:
	_players_t -= dt
	if _players_t <= 0.0:
		_players_t = 0.5
		_players = senseable(get_tree())
	tick(dt, _players)

## In handcuffs right now (the player's Cuffs, or a friend's stand-in; a fake player in a test has none).
static func is_cuffed(p: Object) -> bool:
	var c: Variant = p.get("cuffs")
	return c != null and bool(c.cuffed)

## Everything he can see or hear: the local player and the friends' stand-ins.
static func senseable(tree: SceneTree) -> Array:
	return tree.get_nodes_in_group("player") + tree.get_nodes_in_group(STAND_IN_GROUP)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_F11 and _key_frame != Engine.get_process_frames():
		_key_frame = Engine.get_process_frames()
		debug_labels = not debug_labels

# ---------------------------------------------------------------------------------------------------------
# One step of thinking. `players`: Node3D with stealth_visibility / stealth_noise (0..1), and optionally stealth_light, stealth
# (player_stealth.gd: .stance .move), head_world_position().

func tick(dt: float, players: Array) -> void:
	var t0 := Time.get_ticks_usec()
	age += dt
	if not best.is_empty() and not is_instance_valid(best["player"]):   # a friend left the room between two looks
		best = {}
		_results.clear()
	_sway_t += dt
	_state_t += dt
	alert_left = maxf(0.0, alert_left - dt)
	_stagger_wait = maxf(0.0, _stagger_wait - dt)
	_tick_peace(dt)
	_tick_bound(dt, players)
	_tick_touch(dt, players)
	_sense_acc += dt
	if _sense_acc >= float(cfg["senseEvery"]):
		_sense(_sense_acc, players)
		_sense_acc = 0.0
	match state:
		"patrol", "return":
			_act_unaware(dt)
		"suspicious":
			_act_suspicious(dt)
		"check":
			_act_check(dt)
		"chase":
			_act_chase(dt)
		"search":
			_act_search(dt)
		"stagger":
			_act_stagger()
		"join":
			_act_join(dt)
		"caught":
			if _cuff != null:
				if _cuff_is_guest and not _guest_still_there():
					_drop_cuff()
				else:
					_cuff.advance(dt)
	_update_label(dt)
	if _say_left > 0.0:
		_say_left -= dt
		_say.visible = _say_left > 0.0
	tick_usec += Time.get_ticks_usec() - t0
	tick_count += 1

func set_state(s: String) -> void:
	if s == state:
		return
	var old := state
	state = s
	if not (s in ["patrol", "return"]):
		gawk_left = 0.0   # something more pressing than an empty place
	_state_t = 0.0
	_label_t = 0.0
	state_changed.emit(old, s)

# ---- looking and listening ---------------------------------------------------------------------------------

func _sense(sdt: float, players: Array) -> void:
	_results.clear()
	best = {}
	if age < float(cfg["arrivalGrace"]) or state == "caught" or state == "stagger":
		_drop_eye_ticks()
		spot = 0.0
		hear = 0.0
		return
	for p in players:
		if not is_instance_valid(p) or not (p is Node3D) or peace.has((p as Object).get_instance_id()):
			continue
		if p.has_method("is_sensed") and not p.call("is_sensed"):
			continue   # a friend gone silent: not there
		_results.append(_perceive_player(p as Node3D))
	# Only the free ones can be hunted; a cuffed man is at most looked at (below).
	best = _choose(_results.filter(func(r: Dictionary) -> bool: return not bound.has((r["player"] as Object).get_instance_id())))
	if best.is_empty():
		_chase_seen = false
		spot = maxf(0.0, spot - float(GameData.load_data("stealth")["SPOT"]["forget"]) * sdt)
		hear = maxf(0.0, hear - float(GameData.load_data("stealth")["SPOT"]["forget"]) * sdt)
		_notice_cuffed()
		_feed_eye()
		return
	var rd := float(cfg["reactionDelay"])
	var forget := float(GameData.load_data("stealth")["SPOT"]["forget"])
	var sm := float(best["sight"])
	var hm := float(best["hear"])
	spot = minf(1.0, spot + sdt / rd * Sense.fill_factor(sm)) if sm >= 1.0 else maxf(0.0, spot - forget * sdt)
	hear = minf(1.0, hear + sdt / rd * Sense.fill_factor(hm)) if hm >= 1.0 else maxf(0.0, hear - forget * sdt)
	var sus_s := float(cfg["suspectMargin"])
	var sus_h := float(cfg["suspectHear"])
	if sm >= sus_s or hm >= sus_h:
		_stim_pos = best["pos"]
		_about = best["player"]
		_stim_sight = sm >= sus_s and (sm / sus_s >= hm / sus_h)
		_quiet_t = 0.0
	if sm >= 1.0:
		_last_seen_pos = best["pos"]
	if state == "chase":
		_chase_seen = false
		for r in _results:
			if r["player"] == _target:
				_chase_seen = bool(r["los"]) and (float(r["dist"]) <= float(cfg["chaseKeepDistance"]) or float(r["sight"]) >= 1.0)
				if _chase_seen:
					_last_seen_pos = r["pos"]
	_notice_cuffed()
	_feed_eye()

# Which of them he attends to. In a chase only the one he chases; while he is looking into something, the one it is about,
# unless somebody else is plainly noticed and that one is not; otherwise whoever he notices most.
func _choose(results: Array) -> Dictionary:
	var held: Variant = _target if state == "chase" else (_about if state in ["suspicious", "check", "search", "join"] else null)
	var top: Dictionary = {}
	var mine: Dictionary = {}
	for r in results:
		if top.is_empty() or _score(r) > _score(top):
			top = r
		if held != null and is_instance_valid(held) and r["player"] == held:
			mine = r
	if state == "chase":
		return mine
	if not mine.is_empty() and (float(mine["sight"]) >= float(cfg["suspectMargin"]) or float(mine["hear"]) >= float(cfg["suspectHear"])) \
			and (_score(mine) >= 1.0 or _score(top) < 1.0):
		return mine
	return top

static func _score(r: Dictionary) -> float:
	return maxf(float(r["sight"]), float(r["hear"]))

static func _is_stand_in(p: Object) -> bool:
	return p is Node and (p as Node).is_in_group(STAND_IN_GROUP)

# What he notices about one player right now. Pure numbers (GuardSense) over a few rays.
func _perceive_player(p: Node3D) -> Dictionary:
	var crouched: bool = String(_num_of(p.get("stealth"), "stance", "stand")) == "crouch"
	var h := float(cfg["crouchHeight"] if crouched else cfg["standHeight"])
	var feet := p.global_position
	var chest := feet + Vector3(0.0, h, 0.0)
	var ears := guard.eye_position()
	var to := chest - ears
	var dist := to.length()
	var vis := float(_prop(p, "stealth_visibility", 0.0))
	var light := float(_prop(p, "stealth_light", vis))
	var noise := float(_prop(p, "stealth_noise", 0.0))
	var move_kind := String(_prop(p, "stealth_move", String(_num_of(p.get("stealth"), "move", "walk" if noise > 0.05 else "still"))))
	var gaze := _gaze_yaw()
	var bearing := atan2(-to.x, -to.z)
	var inputs := {
		"dist": dist,
		"angle_off": absf(rad_to_deg(angle_difference(gaze, bearing))),
		"vis": vis,
		"noise": noise,
		"move_level": Sense.move_level_of(move_kind),
		"view_distance": float(cfg["viewDistance"]) * view_mult() * view_scale,
		"eye_scale": float(cfg["coneAngle"]) / float(GameData.load_data("stealth")["EYE"]["refCone"]),
		"hear_running": float(cfg["hearRunning"]) * hear_mult(),
		"muffle": 1.0,
		"cover": 1.0,
		"beam": 0.0,
		"beam_range": float(cfg["beamRange"]),
	}
	# His own torch on you (the beam axis is the real light's): lights you up, in posture.
	if _beam != null and guard.model.is_torch_on():
		var lens := _beam.global_position
		var v := chest - lens
		var ang := (-_beam.global_basis.z).angle_to(v)
		var b := PlayerSense.beam_strength(ang, deg_to_rad(_beam.spot_angle), v.length(), float(cfg["beamRange"]))
		var posture := (vis / light) if light > 0.01 else 1.0
		inputs["beam"] = Sense.beam_visibility(b, posture)
	var res := Sense.perceive(inputs)
	var los := false
	var walls := 0
	var need_rays := float(res["sight"]) >= float(cfg["suspectMargin"]) or float(res["hear"]) >= float(cfg["suspectHear"]) \
		or (state == "chase" and p == _target and dist <= float(cfg["viewDistance"]) * 1.5)
	if need_rays:
		var chest_solid := _blocked(ears, chest, p)
		var chest_glass := chest_solid and _through_glass(ears, chest, p)
		var chest_clear := not chest_solid or chest_glass
		var head_clear := chest_clear
		var head_glass := false
		if not chest_clear and p.has_method("head_world_position"):
			var head: Vector3 = p.call("head_world_position")
			var head_solid := _blocked(ears, head, p)
			head_glass = head_solid and _through_glass(ears, head, p)
			head_clear = not head_solid or head_glass
		los = chest_clear or head_clear
		inputs["cover"] = Sense.cover_of(head_clear, chest_clear)
		# Seen only through a pane (#1274): an unlit man shows much less; with his own torch on, as in the open.
		if (chest_glass or head_glass) and not bool(_num_of(p.get("stealth"), "torch_on", false)):
			inputs["glass"] = float(GameData.load_data("stealth")["SEE_THROUGH"]["unlit"])
		if chest_solid:   # for the ears a pane is the wall it always was
			walls = _walls(ears, chest, p)
			inputs["muffle"] = _muffle(walls, ears, chest, p)
			if not los:
				inputs["beam"] = 0.0   # a wall between: his torch does not light you
		res = Sense.perceive(inputs)
	return {"player": p, "dist": dist, "sight": res["sight"], "hear": res["hear"], "los": los, "walls": walls,
		"pos": feet, "chest": chest, "angle_off": inputs["angle_off"], "inputs": inputs}

## Times his usual hearing range: jumpy after a scare and the depot's alarm multiply, up to the cap.
func hear_mult() -> float:
	return minf(watch_hear_cap, (float(cfg["alertHear"]) if alert_left > 0.0 else 1.0) * watch_hear)

## The same for how far he sees (a cigarette, view_scale, is on top).
func view_mult() -> float:
	return minf(watch_view_cap, (float(cfg["alertView"]) if alert_left > 0.0 else 1.0) * watch_view)

# Where he looks (yaw, radians): at what he is looking at (head turn limited), else his heading plus the swinging of his gaze.
func _gaze_yaw() -> float:
	var body := guard.rotation.y
	if _looking:
		var d := _look_point - guard.global_position
		var lim := deg_to_rad(float(cfg["headMaxYaw"]))
		return body + clampf(angle_difference(body, atan2(-d.x, -d.z)), -lim, lim)
	return body + deg_to_rad(float(cfg["coneSway"])) * sin(TAU * _sway_t / float(cfg["coneSwayPeriod"]))

func _blocked(from: Vector3, to: Vector3, p: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.exclude = _excluded(p)
	return not guard.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# The line is stopped by nothing but a window he can see through (see_through.gd).
func _through_glass(from: Vector3, to: Vector3, p: Node3D) -> bool:
	return SeeThrough.open(guard.get_tree(), guard.get_world_3d().direct_space_state, from, to, _excluded(p))

# How many walls (2 at most count) are between his ears and you (the rule is shared with the player's ears, #980).
func _walls(from: Vector3, to: Vector3, p: Node3D) -> int:
	return WallCount.count(guard.get_world_3d().direct_space_state, from, to, _excluded(p))

# How much of a sound at `to` gets to his ears: round a corner through an open doorway or gate (the player's own test,
# wall_count.gd) it is cornerHearing, whatever stands on the straight line; else each wall dulls it.
func _muffle(walls: int, ears: Vector3, to: Vector3, p: Node3D) -> float:
	if walls > 0 and WallCount.round_corner(guard.get_world_3d().direct_space_state, ears, to, _excluded(p),
			WallCount.openings_here(get_tree())):
		return float(cfg["cornerHearing"])
	return Sense.wall_muffle(walls)


func _excluded(p: Node3D) -> Array[RID]:
	var ex: Array[RID] = [guard.get_rid()]
	if p is CollisionObject3D:
		ex.append((p as CollisionObject3D).get_rid())
	# The host's body is no wall between him and a friend (a friend's body is none for the host either).
	if _is_stand_in(p):
		for other in get_tree().get_nodes_in_group("player"):
			if other is CollisionObject3D:
				ex.append((other as CollisionObject3D).get_rid())
	return ex

static func _prop(o: Object, name_: String, default: Variant) -> Variant:
	var v: Variant = o.get(name_)
	return default if v == null else v

static func _num_of(o: Variant, name_: String, default: Variant) -> Variant:
	if o == null or not (o is Object):
		return default
	var v: Variant = (o as Object).get(name_)
	return default if v == null else v

# ---- within arm's reach (#1085) ------------------------------------------------------------------------------

# Every step, not only at each look (senseEvery): a brush-past just under touchTime must not be rounded up to it.
func _tick_touch(dt: float, players: Array) -> void:
	if not (state in TOUCH_STATES) or age < float(cfg["arrivalGrace"]):
		touch.clear()
		return
	var near := {}
	for p in players:
		if not is_instance_valid(p) or not (p is Node3D):
			continue
		var id := (p as Object).get_instance_id()
		if peace.has(id) or bound.has(id) or (p.has_method("is_sensed") and not p.call("is_sensed")) or not _within_reach(p as Node3D):
			continue
		var t: float = float(touch.get(id, 0.0)) + dt
		near[id] = t
		spot = maxf(spot, minf(1.0, t / float(cfg["touchTime"])))
		if t >= float(cfg["touchTime"]) - 0.0001:   # the margin: 36 steps of 1/60 s are not quite 0.6
			touch.clear()
			_end_look()
			_enter_chase(p as Node3D)
			return
	touch = near

# Flat distance, the same floor (as for the catch), and no wall between: a man behind a thin partition is not touched.
func _within_reach(p: Node3D) -> bool:
	var d := p.global_position - guard.global_position
	if absf(d.y) >= 1.5 or Vector2(d.x, d.z).length() > float(cfg["touchDistance"]):
		return false
	var crouched: bool = String(_num_of(p.get("stealth"), "stance", "stand")) == "crouch"
	var chest := p.global_position + Vector3(0.0, float(cfg["crouchHeight"] if crouched else cfg["standHeight"]), 0.0)
	var eyes := guard.eye_position()
	return not _blocked(eyes, chest, p) or (p.has_method("head_world_position") and not _blocked(eyes, p.call("head_world_position"), p))

# ---- cuffed (#957) -------------------------------------------------------------------------------------------

# Who is in cuffs, or got out of them less than `freeGrace` seconds ago.
func _tick_bound(dt: float, players: Array) -> void:
	for id in _looked.keys():
		_looked[id] = float(_looked[id]) - dt
		if float(_looked[id]) <= 0.0:
			_looked.erase(id)
	for id in bound.keys():
		if not is_instance_id_valid(id):   # a friend who left the room
			bound.erase(id)
	for p in players:
		if not is_instance_valid(p) or not (p is Node3D):
			continue
		var id := (p as Object).get_instance_id()
		if is_cuffed(p):
			bound[id] = [float(cfg["freeGrace"]), (p as Node3D).global_position]
		elif bound.has(id):
			bound[id] = [float(bound[id][0]) - dt, (p as Node3D).global_position]
			if float(bound[id][0]) <= 0.0:
				bound.erase(id)
				_looked.erase(id)

# A cuffed man in his eye or ear and nothing else going on: he turns to him.
func _notice_cuffed() -> void:
	if _stimulated():
		return
	for r in _results:
		var id := (r["player"] as Object).get_instance_id()
		if not bound.has(id):
			continue
		if state == "suspicious" and _cuffed_look and _about == r["player"]:
			_stim_pos = r["pos"]   # he follows him with his eyes while the look lasts
		elif float(r["sight"]) >= float(cfg["suspectMargin"]) or float(r["hear"]) >= float(cfg["suspectHear"]):
			_look_at_cuffed(id, r["player"], r["pos"], float(r["sight"]) >= float(cfg["suspectMargin"]))

# Turns him to a cuffed man: only from the beat, and not again for `cuffedLookEvery` seconds.
func _look_at_cuffed(id: int, who: Object, pos: Vector3, sight: bool) -> bool:
	if not (state in ["patrol", "return"]) or _looked.has(id):
		return false
	_looked[id] = float(cfg["cuffedLookEvery"])
	_stim_pos = pos
	_about = who
	_stim_sight = sight
	_enter_suspicious()
	_cuffed_look = true
	return true

# Whose cuffed spot a noise at `pos` comes from (0: nobody's).
func _cuffed_near(pos: Vector3) -> int:
	for id in bound:
		if _flat_dist(pos, bound[id][1]) <= float(cfg["cuffedNoiseNear"]) and absf(pos.y - (bound[id][1] as Vector3).y) < 3.0:
			return id
	return 0

# The little ticks on a player's HUD: every guard who matters keeps his own entry on that player's eye and the eye shows the
# lowest of each figure (hud_ticks.gd, #1284). Who is no longer fed (peace, gone, out of reach) loses only this guard's entry.
func _feed_eye() -> void:
	var now := {}
	for r in _results:
		var eye := (r["player"] as Node).get_node_or_null("StealthEye")
		if eye == null or not eye.has_method("set_tick"):
			continue
		# farther than eyeFeedRange only while he really hears you (a run on metal or glass carries 42-45 m, #1254) or sees you
		if float(r["dist"]) > float(cfg["eyeFeedRange"]) and float(r["hear"]) < 1.0 and float(r["sight"]) < 1.0:
			continue
		var th := Sense.thresholds_for(r["inputs"])
		# past the full bar only while he really hears you: else he is out of reach (#1254)
		if th["noise"] != null and float(th["noise"]) > 100.0 and float(r["hear"]) < 1.0:
			th["noise"] = null
		if th["vis"] != null:
			th["vis"] = HudTicks.vis_on_bar(float(th["vis"]), r["inputs"])
		if touch.has((r["player"] as Object).get_instance_id()):
			th = {"noise": 1.0, "vis": 1.0}   # at arm's reach anything of you is enough: the bars go red (#1085)
		if th["noise"] == null and th["vis"] == null:
			continue
		now[eye.get_instance_id()] = true
		HudTicks.put(eye, self, HudTicks.NO_VIS if th["vis"] == null else float(th["vis"]), HudTicks.NO_NOISE if th["noise"] == null else float(th["noise"]))
	for id: int in _fed.keys():
		if not now.has(id):
			_drop_eye_id(id)
	_fed = now

# ---- the states ----------------------------------------------------------------------------------------------

func _stimulated() -> bool:
	if best.is_empty():
		return false
	return float(best["sight"]) >= float(cfg["suspectMargin"]) or float(best["hear"]) >= float(cfg["suspectHear"])

func _act_unaware(_dt: float) -> void:
	if state == "return" and _state_t >= float(cfg["returnMaxSeconds"]):
		set_state("patrol")   # he never got back to a route point (blocked?): the patrol takes over anyway
	if _stimulated():
		_enter_suspicious()
	elif gawk_left > 0.0:
		_tick_gawk(_dt)
	elif _sense_acc == 0.0 and age >= float(cfg["arrivalGrace"]):
		_notice_cart()

# ---- an empty place (#1131) ----------------------------------------------------------------------------------

## Calm and free to notice that something is gone: on his round, nothing half noticed, nobody's money in his pocket.
func can_miss_things() -> bool:
	return state in ["patrol", "return"] and age >= float(cfg["arrivalGrace"]) and peace.is_empty() and gawk_left <= 0.0 \
			and not _stimulated()

## Is the spot in his eye: near enough, where he is looking, nothing solid between (up to `short_m` before it)?
func sees_spot(at: Vector3, range_m: float, cone_share: float, floor_m: float, short_m: float) -> bool:
	var eyes := guard.eye_position()
	var to := at - eyes
	if absf(at.y - guard.global_position.y) > floor_m or Vector2(to.x, to.z).length() > range_m:
		return false
	if absf(angle_difference(_gaze_yaw(), atan2(-to.x, -to.z))) > deg_to_rad(float(cfg["coneAngle"]) * cone_share):
		return false
	return not _blocked(eyes, eyes + to * maxf(0.0, 1.0 - short_m / maxf(to.length(), 0.001)), null)

## He stops and looks at it. Only a look: it tells him nothing about where anybody is.
func gawk(at: Vector3, seconds: float) -> void:
	gawk_left = seconds
	_gawk_turn = 0.0
	_gawk_at = at
	_looking = true
	_look_point = at
	guard.stop()
	guard.model.look_at_point(at)

## Something has stirred the whole depot: he stops and looks to one side, then the other (#1131).
func look_round(seconds: float, side: float) -> void:
	var there := guard.forward().rotated(Vector3.UP, side * deg_to_rad(80.0)) * 10.0
	_gawk_then = guard.eye_position() - there
	gawk(guard.eye_position() + there, seconds)
	_gawk_turn = seconds / 2.0

func _tick_gawk(dt: float) -> void:
	gawk_left -= dt
	if _gawk_turn > 0.0 and gawk_left <= _gawk_turn:
		_gawk_turn = 0.0
		_gawk_at = _gawk_then
		_look_point = _gawk_then
		guard.model.look_at_point(_gawk_then)
	_turn_toward_point(_gawk_at, dt)
	if gawk_left <= 0.0:
		gawk_left = 0.0
		_end_look()
		guard.resume_route(state == "return")   # on with his round

# A loaded scrap cart left standing, close and in his eye (#851, numbers in cart.json): he walks up to look, the same way he
# goes to a noise. Once per spot it stands in, or he would stop at it on every round.
func _notice_cart() -> void:
	var cart := get_tree().get_first_node_in_group("scrap_cart") as Node3D
	if cart == null or int(cart.get("holder")) != 0 or cart.get("pusher") != null or (cart.get("load_ids") as Array).is_empty():
		return
	var at := cart.global_position
	if _odd_seen.distance_to(at) < 1.0:
		return
	var cart_cfg: Dictionary = cart.get("cfg")
	var eyes := guard.eye_position()
	var aim := at + Vector3.UP * 0.6
	var to := aim - eyes
	if to.length() > float(cart_cfg["guardSeesM"]) \
			or absf(angle_difference(_gaze_yaw(), atan2(-to.x, -to.z))) > deg_to_rad(float(cart_cfg["guardSeesDeg"])) \
			or _blocked(eyes, aim, cart):
		return
	_odd_seen = at
	var short := guard.global_position - at
	short.y = 0.0
	_stim_pos = at + short.limit_length(1.5)  # he stops beside it, not in it
	_about = null
	_stim_sight = false
	_quiet_t = 0.0
	_end_look()
	if not _delegated():
		_enter_check()

func _enter_suspicious() -> void:
	_cuffed_look = false
	set_state("suspicious")
	guard.stop()
	_quiet_t = 0.0
	_half_t = 0.0
	_looking = true
	_look_point = _stim_pos + Vector3(0.0, 1.0, 0.0)
	guard.model.look_at_point(_look_point)
	guard.model.play("shine_torch" if _stim_sight else "look_around")

func _act_suspicious(dt: float) -> void:
	_quiet_t += dt
	_look_point = _stim_pos + Vector3(0.0, 1.0, 0.0)
	guard.model.look_at_point(_look_point)
	_turn_toward_point(_stim_pos, dt)
	if spot >= 1.0 and not best.is_empty():
		_enter_chase(best["player"] as Node3D)
	elif hear >= 1.0:
		if not _delegated():
			_enter_check()
	elif _wants_a_closer_look(dt):
		if not _delegated():
			_check_half_noticed()
	elif _quiet_t >= float(cfg["suspiciousFor"]) and spot <= 0.0 and hear <= 0.0:
		_end_look()
		if _cuffed_look and _about != null and is_instance_valid(_about) and is_cuffed(_about):
			_say_line()   # seen him, still in his cuffs
		_go_back(false)

# Half noticed for long enough (#1092). Not while it is plainly there: then he is getting sure and chases from where he stands.
func _wants_a_closer_look(dt: float) -> bool:
	if not best.is_empty() and _score(best) >= 1.0:
		return false
	if _stimulated():
		_half_t += dt
	# The margin: 150 steps of 1/60 s are not quite 2.5. The second cap: a shape that comes and goes never adds up to checkAfter.
	return _half_t > 0.0 and (_half_t >= float(cfg["checkAfter"]) - 0.0001 or _state_t >= float(cfg["suspiciousMaxSeconds"]))

# He goes to see, his eyes and torch on the spot while he walks.
func _check_half_noticed() -> void:
	_enter_check()
	_looking = true
	_look_point = _check_pos + Vector3(0.0, 1.0, 0.0)
	guard.model.look_at_point(_look_point)

func _enter_check() -> void:
	set_state("check")
	hear = 0.0
	_phase = "walk"
	_looking = false
	guard.model.clear_look()
	_check_pos = _stim_pos
	guard.go_to(_check_pos, false, guard.check_speed)

# A pair's old man hands what he heard or half saw to the young one (#1105): he stays, standing, and looks that way.
# False = no pair, he is not free to (mid-chase and such), or the young one is busy: then he acts as any guard.
func _delegated() -> bool:
	if not delegate.is_valid() or not (state in ["patrol", "return", "suspicious", "join"]) or not bool(delegate.call(_stim_pos, _about if is_instance_valid(_about) else null)):
		return false
	hear = 0.0
	if state != "join":   # already on his way after him: keep walking
		if state != "suspicious":
			_enter_suspicious()
		_cuffed_look = false
		_quiet_t = 0.0
		_half_t = 0.0
		_state_t = 0.0
		_look_point = _stim_pos + Vector3(0.0, 1.0, 0.0)
		guard.model.look_at_point(_look_point)
	return true

# Sent to look at a spot: by a noise (hear_point) or by the old man of the pair.
func send_to_check(pos: Vector3, about: Object = null) -> void:
	_stim_pos = pos
	_about = about
	_stim_sight = false
	_quiet_t = 0.0
	if state == "check":   # already on his way somewhere else: this one is newer
		_phase = "walk"
		_state_t = 0.0
		_check_pos = pos
		_end_look()
		guard.go_to(pos, false, guard.check_speed)
		return
	_end_look()
	_enter_check()

# The old man sets off after the young one (the duo walks him from here).
func join(about: Object) -> void:
	set_state("join")
	_about = about
	_cuffed_look = false
	hear = 0.0
	guard.stop()

func _act_join(dt: float) -> void:
	if spot >= 1.0 and not best.is_empty():
		_enter_chase(best["player"] as Node3D)
		return
	if hear >= 1.0:
		hear = 0.0
		_delegated()
	_looking = true
	_look_point = join_face + Vector3(0.0, 1.0, 0.0)
	guard.model.look_at_point(_look_point)
	if guard.get_state() == "hold":
		_turn_toward_point(join_face, dt)

func _act_check(dt: float) -> void:
	if spot >= 1.0 and not best.is_empty():
		_enter_chase(best["player"] as Node3D)
		return
	if hear >= 1.0 and _flat_dist(_stim_pos, _check_pos) > 3.0:
		_phase = "walk"      # a new noise somewhere else: go there instead
		_end_look()
		hear = 0.0
		_check_pos = _stim_pos
		guard.go_to(_check_pos, false, guard.check_speed)
	if _phase == "walk":
		if guard.is_arrived() or guard.get_state() == "hold" or _state_t > float(cfg["checkMaxSeconds"]):
			_phase = "look"
			_phase_t = 0.0
			_base_yaw = guard.rotation.y
			_end_look()
			guard.stop()
			guard.model.play("look_around")
	else:
		_phase_t += dt
		_pan(_phase_t, 0.6 * float(cfg["searchPan"]), dt)
		if _phase_t >= float(cfg["checkLookSeconds"]):
			_go_back(true)

# A noise that is not the player's footsteps: a thrown stone landing (#323, Throwing.make_noise). `loudness` is 0..1 like the
# player's noise (1 = a sprint, heard `hearRunning` metres away in the open). Same ear as for the player: loudness over distance,
# cut by up to two walls (less round a corner, _muffle), against his threshold (and jumpier while alert). Heard: he goes to look at that spot (check), then back
# to his beat (the usual check -> return flow). A man who is chasing, cuffing, staggering, or just arrived pays no attention.
# `source` (optional): where the sound really came from, if that is not where he should go to look (the dog barks at his heel
# at something far away: he hears the bark at the dog, but walks to what it barks at, #542). Default: `pos` itself.
# Host only (is_authority). Returns true if he turned to it.
func hear_point(pos: Vector3, loudness: float, source := Vector3.INF) -> bool:
	if not is_authority() or guard == null or not guard.is_inside_tree():
		return false
	if state == "caught" or state == "chase" or state == "stagger" or state == "shakedown" or age < float(cfg["arrivalGrace"]):
		return false
	if _stagger_wait > 0.0 and pos == smashed_on_me:
		return false   # another bottle on him too soon (#758): it must not pull him off the search. Others hear it.
	var ears := guard.eye_position()
	var from := source if source.is_finite() else pos
	var aim := from + Vector3(0.0, 0.1, 0.0)   # a hair above the floor, so the ray does not end inside it
	var run := float(cfg["hearRunning"]) * hear_mult()
	var muffle := 1.0
	if _blocked(ears, aim, null):
		var walls := _walls(ears, aim, null)
		# too faint even round a corner: no rays spent looking for one
		var near := Sense.hearing_margin(loudness * 100.0, ears.distance_to(from), Sense.hear_threshold(run), float(cfg["cornerHearing"])) >= 1.0
		muffle = _muffle(walls, ears, aim, null) if near else Sense.wall_muffle(walls)
	if Sense.hearing_margin(loudness * 100.0, ears.distance_to(from), Sense.hear_threshold(run), muffle) < 1.0:
		return false
	var cuffed_id := _cuffed_near(pos)
	if cuffed_id != 0:   # his own noise: a turn of the head, never a walk over to him
		return _look_at_cuffed(cuffed_id, instance_from_id(cuffed_id), bound[cuffed_id][1], false)
	_stim_pos = pos
	_about = null
	_stim_sight = false
	_quiet_t = 0.0
	if _delegated() or state == "join":   # joining: he is on his way there already
		return true
	send_to_check(pos)
	return true

func _enter_chase(p: Node3D) -> void:
	set_state("chase")
	_target = p
	_about = p
	spot = 0.0
	hear = 0.0
	_chase_t = 0.0
	_lost_t = 0.0
	_seen_run = 0.0
	_repath_t = 0.0
	_chase_seen = true
	_last_seen_pos = p.global_position
	_looking = true
	_look_point = p.global_position + Vector3(0.0, 1.0, 0.0)
	guard.model.look_at_point(_look_point)
	guard.go_to(_last_seen_pos, true)

func _act_chase(dt: float) -> void:
	if _target == null or not is_instance_valid(_target):
		_enter_search()
		return
	if bound.has(_target.get_instance_id()):
		_go_back(false)   # he is in cuffs already: nothing to run after
		return
	_chase_t += dt
	_lost_t = 0.0 if _chase_seen else _lost_t + dt
	if _chase_seen:
		_look_point = _target.global_position + Vector3(0.0, 1.0, 0.0)
		guard.model.look_at_point(_look_point)
	# Arm's reach, a clear line, same floor: got you.
	var d := _target.global_position - guard.global_position
	if _chase_seen and Vector2(d.x, d.z).length() <= float(cfg["catchDistance"]) and absf(d.y) < 1.5 and _can_reach(_target):
		_catch(_target)
		return
	_seen_run = _seen_run + dt if _chase_seen else 0.0
	if _seen_run >= float(cfg["releaseDogAfter"]):
		_let_dog_go()
	_repath_t -= dt
	if _repath_t <= 0.0:
		_repath_t = float(cfg["chaseRepath"])
		guard.go_to(_target.global_position if _chase_seen else _last_seen_pos, true)
	if _lost_t >= float(cfg["giveUpTime"]) or _chase_t >= float(cfg["chaseMaxTime"]) * watch_chase:
		_enter_search()

# Hands do not pass a window his eye does (see_through.gd, #1274): a solid-clear line to the chest or the head.
func _can_reach(p: Node3D) -> bool:
	var crouched: bool = String(_num_of(p.get("stealth"), "stance", "stand")) == "crouch"
	var ears := guard.eye_position()
	if not _blocked(ears, p.global_position + Vector3(0.0, float(cfg["crouchHeight"] if crouched else cfg["standHeight"]), 0.0), p):
		return true
	return p.has_method("head_world_position") and not _blocked(ears, p.call("head_world_position"), p)

# His dog, if he has one, goes after the one he is chasing. It may refuse (at a sausage, tired): then he asks again next step.
func _let_dog_go() -> void:
	var dog := guard.get_node_or_null("Dog")
	if dog != null and dog.has_method("let_go") and bool(dog.call("let_go", _target)):
		_seen_run = 0.0

func _enter_search(run := false) -> void:
	set_state("search")
	_looking = false
	guard.model.clear_look()
	_search_left = maxf(float(cfg["searchMinSeconds"]), float(cfg["memoryTime"]) - _lost_t)
	_phase = "walk"
	guard.go_to(_last_seen_pos, run)

func _act_search(dt: float) -> void:
	_search_left -= dt
	if spot >= 1.0 and not best.is_empty():
		_enter_chase(best["player"] as Node3D)
		return
	if hear >= 1.0:
		_enter_check()
		return
	if _phase == "walk":
		if guard.is_arrived() or guard.get_state() == "hold":
			_phase = "look"
			_phase_t = 0.0
			_base_yaw = guard.rotation.y
			guard.stop()
			guard.model.play("look_around")
	else:
		_phase_t += dt
		_pan(_phase_t, float(cfg["searchPan"]), dt)
	if _search_left <= 0.0:
		_go_back(true)

# ---- hit on the head (#758) ----------------------------------------------------------------------------------

## A bottle on his head (ThrownBottle). `thrown_from`: where the thrower stood at the throw; `thrower` may be null. Returns false
## when it does not stagger him: cuffing somebody, just arrived, or staggered less than `againAfter` seconds ago. Host only.
func stagger(thrown_from: Vector3, thrower: Object = null) -> bool:
	if not is_authority() or guard == null or not guard.is_inside_tree():
		return false
	if state == "caught" or age < float(cfg["arrivalGrace"]) or _stagger_wait > 0.0:
		return false
	_stagger_wait = float(stagger_cfg["againAfter"])
	_thrown_from = thrown_from
	_about = thrower
	_drop_eye_ticks()   # he notices nobody now
	_results.clear()
	best = {}
	spot = 0.0
	hear = 0.0
	_end_look()
	guard.stop()
	set_state("stagger")
	guard.model.play("stagger")
	return true

func _act_stagger() -> void:
	if _state_t < float(stagger_cfg["seconds"]):
		return
	# Somebody else has cuffed the thrower meanwhile: the peace holds for this one too.
	if _about != null and is_instance_valid(_about) and (peace.has(_about.get_instance_id()) or bound.has(_about.get_instance_id())):
		_go_back(true)
		return
	_last_seen_pos = _thrown_from
	_lost_t = 0.0
	alert_left = float(cfg["alertSeconds"])
	_enter_search(true)

# Back to the beat; `jumpy` = he stays on edge for a while after a real scare.
func _go_back(jumpy: bool) -> void:
	set_state("return")
	_looking = false
	guard.model.clear_look()
	if jumpy:
		alert_left = float(cfg["alertSeconds"])
	spot = 0.0
	hear = 0.0
	var dog := guard.get_node_or_null("Dog")
	if dog != null and dog.has_method("call_back"):
		dog.call("call_back")   # he has given up: the dog too
	guard.resume_route(true)

func _end_look() -> void:
	_looking = false
	guard.model.clear_look()

func _on_waypoint(_i: int) -> void:
	if state == "return":
		set_state("patrol")

func _catch(p: Node3D) -> void:
	if peace.has(p.get_instance_id()):
		return   # another guard has him already
	if bribe != null and bribe.take_catch(self, p):
		return   # he wants money first
	set_state("caught")
	# From this moment the others (and the dogs) leave him to this one; the 30 s proper start when the scene ends.
	var k: Dictionary = GameData.load_data("cuffing")
	grant_peace(get_tree(), p, float(k["CUFFING"]["total"]) + float(k["CUFFED"]["peaceSeconds"]))
	caught_count += 1
	_looking = false
	guard.stop()
	guard.model.play("cuff")
	caught.emit(p)
	_cuff_player = p
	_cuff_is_guest = _is_stand_in(p)
	# The cuffing scene (#241) runs first; the bag is taken when it is over (see _on_cuffed).
	_cuff = CuffScene.start(guard, p, self, _cuff_is_guest)
	_cuff.finished.connect(_on_cuffed)
	if _cuff_is_guest:
		# A friend's figure is no body to him: without this a runner brakes straight through the guest (#912).
		guard.velocity = Vector3.ZERO
		if p.has_method("caught_by"):
			p.call("caught_by", guard)   # his machine plays it on him

# The raid goes on: bag taken, cuffs on, "Spadaj." and he walks back to his beat.
func _on_cuffed() -> void:
	var p: Node3D = _cuff_player if is_instance_valid(_cuff_player) else null
	var raid := _find_raid()
	if raid != null and raid.has_method("cuffed") and not _cuff_is_guest:   # a guest's bag is taken on his machine
		raid.call("cuffed", p)
	if p != null:
		grant_peace(get_tree(), p, float((GameData.load_data("cuffing")["CUFFED"] as Dictionary)["peaceSeconds"]))
	if _cuff != null:
		_cuff.release()
		_cuff = null
	_cuff_player = null
	_say_line()
	_go_back(false)

# A guest who left the room or the raid (silent) mid-scene: nobody to cuff.
func _guest_still_there() -> bool:
	return is_instance_valid(_cuff_player) and bool(_cuff_player.call("is_sensed"))

func _drop_cuff() -> void:
	_cuff.release()
	_cuff = null
	_cuff_player = null
	_go_back(false)

# ---- peace (#241) -------------------------------------------------------------------------------------------

## Every guard and dog stops reacting to `p` for `seconds` (host side: the brains live there).
static func grant_peace(tree: SceneTree, p: Node, seconds: float) -> void:
	for g in tree.get_nodes_in_group("guard"):
		var b := (g as Node).get_node_or_null("Brain")
		if b != null and b.has_method("leave_alone"):
			b.call("leave_alone", p, seconds)
	for d in tree.get_nodes_in_group("dog"):
		if d.has_method("leave_alone"):
			d.call("leave_alone", p, seconds)

## This guard drops whatever he was doing about `p` and ignores him for `seconds`.
func leave_alone(p: Node, seconds: float) -> void:
	peace[p.get_instance_id()] = seconds
	var mine := (state in ["chase", "shakedown"] and _target == p) or (state in ["suspicious", "check", "search", "join"] and _about == p)
	if mine:
		_go_back(false)
	_drop_eye_tick(p)

# Takes this guard's ticks off `p`'s HUD.
func _drop_eye_tick(p: Node) -> void:
	if p == null or not is_instance_valid(p):
		return
	var eye := p.get_node_or_null("StealthEye")
	if eye != null:
		_fed.erase(eye.get_instance_id())
		_drop_eye_id(eye.get_instance_id())

func _drop_eye_id(eye_id: int) -> void:
	if is_instance_id_valid(eye_id):
		HudTicks.drop(instance_from_id(eye_id) as Node, get_instance_id())

# Off every HUD: he has stopped looking (hit, cuffing, gone).
func _drop_eye_ticks() -> void:
	for id: int in _fed:
		_drop_eye_id(id)
	_fed.clear()

func _exit_tree() -> void:
	_drop_eye_ticks()

func _tick_peace(dt: float) -> void:
	for id in peace.keys():
		peace[id] = float(peace[id]) - dt
		if float(peace[id]) <= 0.0:
			peace.erase(id)

func _say_line() -> void:
	say_line({})

## Shows a line over his head and passes it on to the friends. `line` {ru, pl} (empty = "Spadaj."); `key`, `n`: which one it is,
## for the guest (GuardDuo.LINE_KEYS).
func say_line(line: Dictionary, key := -1, n := 0) -> void:
	_say = speech_bubble(guard, line)
	_say_left = float((GameData.load_data("cuffing")["CUFFED"] as Dictionary)["speech"]["seconds"])
	get_tree().call_group(HEARERS_GROUP, "guard_said", guard, key, n)

## A short bubble over his head, heard only close up, hidden by walls (moodboard, Raid HUD). Shown; the caller hides it.
## Static: a guest's copy of a guard has no brain and says it too (net_guards.gd).
## `line` {ru, pl}: his Russian words with the Polish small and grey underneath (moodboard); empty = cuffing.json's "Spadaj.".
static func speech_bubble(g: GuardPatrol, line := {}) -> Label3D:
	var c: Dictionary = (GameData.load_data("cuffing")["CUFFED"] as Dictionary)["speech"]
	var say := g.get_node_or_null("Says") as Label3D
	if say == null:
		say = Bubble.new()
		say.name = "Says"
		say.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		say.font = PixelFont.body()   # the HUD's pixel letters (#951)
		say.font_size = 40
		say.outline_size = 14
		say.pixel_size = 0.0045
		say.modulate = Palette.TEXT_PAPER
		say.outline_modulate = Palette.PANEL_DARK
		say.visibility_range_end = float(c["range"])
		g.add_child(say)
	var sub := say.get_node_or_null("Pl") as Label3D
	say.set("grows", not line.is_empty())
	if line.is_empty():
		say.text = String(c["text"])
		say.position = Vector3(0.0, 2.05, 0.0)
		say.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		say.autowrap_mode = TextServer.AUTOWRAP_OFF
		if sub != null:
			sub.visible = false
	else:
		if sub == null:
			sub = say.duplicate(0) as Label3D
			sub.name = "Pl"
			sub.pixel_size = 0.0036   # smaller by the size of a pixel: the font only comes in whole multiples
			sub.modulate = Palette.TEXT_GREY
			sub.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sub.width = 520.0
			sub.position = Vector3(0.0, -0.02, 0.0)
			say.add_child(sub)
		# Russian grows upwards from the join, Polish downwards: long lines wrap without covering each other.
		say.text = String(line["ru"])
		say.position = Vector3(0.0, 2.14, 0.0)
		say.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		say.width = 520.0
		sub.text = String(line["pl"])
		sub.visible = true
	say.visible = true
	return say

func _find_raid() -> Node:
	if _raid != null and is_instance_valid(_raid):
		return _raid
	var n: Node = self
	while n != null:
		var r := n.get_node_or_null("RaidRun")
		if r != null:
			_raid = r
			return r
		n = n.get_parent()
	return null

# ---- turning the body ---------------------------------------------------------------------------------

func _turn_toward_point(p: Vector3, dt: float) -> void:
	var d := p - guard.global_position
	if Vector2(d.x, d.z).length() < 0.2:
		return
	_turn_to(atan2(-d.x, -d.z), dt)

func _turn_to(yaw: float, dt: float) -> void:
	var step := float(cfg["turnRate"]) * dt
	guard.rotation.y += clampf(angle_difference(guard.rotation.y, yaw), -step, step)

# His body swings to each side around the heading he stopped with: a man looking round for you.
func _pan(t: float, amount_deg: float, dt: float) -> void:
	_turn_to(_base_yaw + deg_to_rad(amount_deg) * sin(t * 0.9), dt)

static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# ---- debug ---------------------------------------------------------------------------------------------------

func _update_label(dt: float) -> void:
	if not OS.is_debug_build():
		return
	if _label == null:
		if not debug_labels:
			return
		_label = Label3D.new()
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.no_depth_test = true
		_label.pixel_size = 0.006
		_label.position = Vector3(0.0, 2.3, 0.0)
		guard.add_child(_label)
	_label.visible = debug_labels
	_label_t -= dt
	if debug_labels and _label_t <= 0.0:
		_label_t = 0.2
		_label.text = "%s  see %d%%  hear %d%%" % [state, roundi(spot * 100.0), roundi(hear * 100.0)]
