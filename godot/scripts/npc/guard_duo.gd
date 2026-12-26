# The second pair of depot 6 guards (#1105): young Kapiszon walks the beat in front, old Musor trails him. Everything that
# needs BOTH men is here; each still thinks with his own GuardBrain. Host only (Depot6Guards builds it when both have brains;
# a guest's copies are moved and told their lines by net_guards.gd).
#   trail   the old one has no beat: he is walked after the young one and hurries when left far behind
#   wait    the young one stops while the old one is too far back (never longer than waitMax in a row)
#   send    the old one hears something: "Капишон, проверь!", the young one goes, he stays and looks
#   join    the young one has been at it for joinAfter: the old one follows, slower, and stops short of the spot
#   smoke   now and then the old one stops for a cigarette and sees much less
# Test: test/guard_duo_test.gd drives tick(dt) by hand. Numbers and lines: data/guards.json DUO_TUNING, DUO_LINES.
class_name GuardDuo
extends Node

const GameData := preload("res://scripts/game_data.gd")
# The lines of DUO_LINES this file says. A guest is told the place in this list (net_guards.gd): append only.
const LINE_KEYS := ["patrol", "suspicious", "send", "join", "smoke", "chase", "giveup", "shakedown", "bribed", "warn", "gap", "wary", "callOut", "callBack"]
const BUSY := ["check", "search", "chase"]                 # the young one is at something: the old one follows
const DONE := ["patrol", "return", "suspicious"]           # ... and is no longer
const SENDABLE := ["patrol", "return", "check", "suspicious"]
const CALM := ["patrol", "return"]                         # the old one trails

var young: GuardBrain
var old: GuardBrain
var smoking := false
var waiting := false
var smoke_gap := 1.0         # the depot's alarm (#1131, depot6_alertness.gd): times the quiet between two cigarettes,
var smoke_ban := false       # none at all,
var hushed := false          # and no idle talk (he mutters something else)
var rng := RandomNumberGenerator.new()
var _young_cfg: Dictionary
var _old_cfg: Dictionary
var _delegate_cd := 0.0
var _answer_in := 0.0        # seconds until the young one answers the order
var _busy_t := 0.0
var _join_t := 0.0
var _join_spent := false     # joinMax ran out: not again until the young one is done
var _repath := 0.0
var _trailing := false
var _wait_t := 0.0
var _walk_on := 0.0          # seconds the young one walks on after a full wait
var _smoke_in := 0.0
var _smoke_left := 0.0
var _calm_left := 0.0        # seconds after a chase with no smoke
var _talk_in := 0.0
var _old_talks := false
var _chased := {}            # brain -> he has said his chase line for this chase

static func create(young_brain: GuardBrain, old_brain: GuardBrain) -> GuardDuo:
	var d := GuardDuo.new()
	d.name = "Duo" + old_brain.guard.guard_id
	d.young = young_brain
	d.old = old_brain
	return d

## One of the guard's lines, or {} when there is no such one. A man with none of his own for it says everybody's
## (GUARD_LINES: Kaban's and Suchar's bribe lines, #1117).
static func line(variant: String, key: int, n: int) -> Dictionary:
	if key < 0 or key >= LINE_KEYS.size():
		return {}
	var data := GameData.load_data("guards")
	var all: Array = (data["DUO_LINES"] as Dictionary).get(variant, {}).get(LINE_KEYS[key], (data["GUARD_LINES"] as Dictionary).get(LINE_KEYS[key], []))
	return all[n] if n >= 0 and n < all.size() else {}

func _ready() -> void:
	var c: Dictionary = GameData.load_data("guards")["DUO_TUNING"]
	_young_cfg = c["young"]
	_old_cfg = c["old"]
	rng.randomize()
	_smoke_in = _between(_old_cfg["smokeEvery"])
	_talk_in = _between(_old_cfg["talkEvery"])
	old.delegate = _delegate
	young.state_changed.connect(_on_state.bind(young))
	old.state_changed.connect(_on_state.bind(old))

func _physics_process(dt: float) -> void:
	tick(dt)

func tick(dt: float) -> void:
	if not is_instance_valid(young) or not is_instance_valid(old):
		return
	_delegate_cd = maxf(0.0, _delegate_cd - dt)
	if young.state == "chase" or old.state == "chase":
		_calm_left = float(_old_cfg["calmAfterChase"])
	else:
		_calm_left = maxf(0.0, _calm_left - dt)
	if _answer_in > 0.0:
		_answer_in -= dt
		if _answer_in <= 0.0 and young.state == "check":
			say(young, "suspicious")
	_tick_join(dt)
	_tick_smoke(dt)
	if old.state in CALM and not smoking and old.gawk_left <= 0.0:
		_trail(dt)
	_tick_wait(dt)
	_tick_talk(dt)

func say(who: GuardBrain, key: String) -> void:
	var all: Array = (GameData.load_data("guards")["DUO_LINES"] as Dictionary).get(who.guard.variant, {}).get(key, [])
	if all.is_empty():
		return
	var n := rng.randi_range(0, all.size() - 1)
	who.say_line(all[n], LINE_KEYS.find(key), n)

func _between(r: Array) -> float:
	return rng.randf_range(float(r[0]), float(r[1]))

func _gap() -> float:
	var d := young.guard.global_position - old.guard.global_position
	return Vector2(d.x, d.z).length()

# Who the young one is after, or null: a friend's stand-in may have left the room (freed) meanwhile.
func _young_about() -> Object:
	return young._about if is_instance_valid(young._about) else null

# The old one asks: does the young one take this? (GuardBrain._delegated). Inside the cooldown still yes: he only re-aims.
func _delegate(pos: Vector3, about: Object) -> bool:
	if not (young.state in SENDABLE) or young.age < float(young.cfg["arrivalGrace"]):
		return false
	if _delegate_cd <= 0.0:
		_delegate_cd = float(_old_cfg["delegateCooldown"])
		say(old, "send")
		_answer_in = float(_young_cfg["answerAfter"])
		young.send_to_check(pos, about)
	return true

# ---- walking the beat ----------------------------------------------------------------------------------------

func _trail(dt: float) -> void:
	var gap := _gap()
	var near := float(_old_cfg["followGap"])
	var far := near + float(_old_cfg["followSlack"])
	if old.state == "return" and gap <= far:
		old.set_state("patrol")   # back at his side: his "return" ends here, he has no route point to reach
	if gap > far or (waiting and gap > near):   # waited for: he comes right up, or both would stand
		if not _trailing:
			_repath = 0.0
		_trailing = true
	elif gap <= near:
		_trailing = false
	if not _trailing:
		if old.guard.get_state() != "hold":
			old.guard.stop()
		return
	_repath -= dt
	if _repath <= 0.0:
		_repath = float(_old_cfg["followRepath"])
		var speed := float(_old_cfg["catchUpSpeed"]) if gap > float(_old_cfg["catchUpGap"]) else old.guard.walk_speed
		old.guard.retarget(young.guard.global_position, false, speed)

func _tick_wait(dt: float) -> void:
	_walk_on = maxf(0.0, _walk_on - dt)
	if young.state != "patrol" or young.gawk_left > 0.0:
		waiting = false   # whatever took him off the beat also sends him back to it
		return
	if not waiting:
		if _gap() > float(_young_cfg["leadMax"]) and _walk_on <= 0.0 and young.guard.get_state() == "patrol":
			waiting = true
			_wait_t = 0.0
			young.guard.stop()
			young.guard.model.play("look_around")
		return
	if not smoking:
		_wait_t += dt
	var tired := _wait_t >= float(_young_cfg["waitMax"]) and not smoking   # a stuck old man never freezes the pair
	if tired or _gap() < float(_young_cfg["leadResume"]):
		waiting = false
		if tired:
			_walk_on = float(_young_cfg["waitWalk"])
		young.guard.resume_route(false)

# ---- following him to it -------------------------------------------------------------------------------------

func _tick_join(dt: float) -> void:
	if young.state in BUSY:
		_busy_t += dt
	elif young.state in DONE:
		_busy_t = 0.0
		_join_spent = false
	if old.state != "join":
		if young.state in BUSY and _busy_t >= float(_old_cfg["joinAfter"]) and not _join_spent \
				and (old.state in CALM or (old.state == "suspicious" and old.spot <= 0.0)):
			_join_t = 0.0
			_repath = 0.0
			_end_smoke()
			old.join(_young_about())
			say(old, "join")
		return
	_join_t += dt
	if _join_t >= float(_old_cfg["joinMax"]):
		_join_spent = true
	if _join_spent or young.state in DONE:
		old._go_back(false)
		return
	var about := _young_about()
	if about != null:
		old._about = about
	var hot := young.state == "chase"
	var at: Vector3 = young._check_pos if young.state == "check" else young._last_seen_pos
	old.join_face = at
	var stop := float(_old_cfg["cuffRange"] if hot else _old_cfg["joinStop"])
	var d := at - old.guard.global_position
	var far := Vector2(d.x, d.z).length()
	var standing := old.guard.get_state() == "hold"
	if far <= stop:
		if not standing:
			old.guard.stop()
		return
	_repath -= dt
	if (standing and far > stop + 0.5) or (not standing and _repath <= 0.0):
		_repath = float(_old_cfg["followRepath"])
		var speed := old.guard.run_speed * float(_old_cfg["joinPursuit"]) if hot else old.guard.walk_speed * float(_old_cfg["joinSpeed"])
		old.guard.retarget(at, hot, speed)

# ---- the cigarette, and talk ---------------------------------------------------------------------------------

func _tick_smoke(dt: float) -> void:
	if smoking:
		_smoke_left -= dt
		if old.state != "patrol" or old._stimulated() or _smoke_left <= 0.0 or smoke_ban:
			_end_smoke()
		return
	if old.state != "patrol" or old.gawk_left > 0.0 or smoke_ban:
		return
	_smoke_in -= dt / smoke_gap
	if _smoke_in <= 0.0 and young.state in CALM and _calm_left <= 0.0:
		start_smoke()

func start_smoke() -> void:
	smoking = true
	_trailing = false
	_smoke_left = float(_old_cfg["smokeFor"])
	_smoke_in = _between(_old_cfg["smokeEvery"])
	old.view_scale = float(_old_cfg["smokeView"])
	old.guard.stop()
	old.guard.model.play("smoke" if GuardPose.STATE_WEIGHTS.has("smoke") else "idle")
	say(old, "smoke")

func _end_smoke() -> void:
	if not smoking:
		return
	smoking = false
	old.view_scale = 1.0
	if old.state == "patrol":
		old.guard.model.play("idle")

func _tick_talk(dt: float) -> void:
	_talk_in -= dt
	if _talk_in > 0.0 or smoking or hushed or young.state != "patrol" or old.state != "patrol" or young.gawk_left > 0.0 or old.gawk_left > 0.0:
		return
	_talk_in = _between(_old_cfg["talkEvery"])
	_old_talks = not _old_talks
	say(old if _old_talks else young, "patrol")

# "Chase" once when he starts after somebody, "giveup" once when he comes back without him.
func _on_state(was: String, now: String, who: GuardBrain) -> void:
	if now == "chase" and not _chased.get(who, false):
		_chased[who] = true
		say(who, "chase")
	elif now == "return" or now == "patrol":
		if now == "return" and was == "search" and _chased.get(who, false):
			say(who, "giveup")
		_chased[who] = false
