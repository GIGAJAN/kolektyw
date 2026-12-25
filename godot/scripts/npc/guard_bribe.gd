# Depot 6 (#1117): Kaban and Suchar take money instead of cuffing, but only outside the works, the warehouse yard and the wagon
# graveyard ("noBribe"). One node for the whole place, host only (Depot6Guards builds it). GuardBrain._catch() asks take_catch()
# first; while an offer stands the guard is in the brain state "shakedown" and THIS node moves it on:
#   paid (pay())              money off, "bribed", back to the beat; takers and their dogs ignore that player for `peace` s
#   time up                   the normal cuffing
#   away past giveUpDistance  a chase, and no second offer from that guard until he is back on patrol
#   into a noBribe rect       cuffs if in reach, else a chase (and a bought peace ends there at once)
#   somebody else cuffs, a bottle, the player gone / out / cuffed / stopped by a screen: the offer is dropped
# A second taker who gets there joins the talk: one offer per player. Numbers: data/depot6/guards.json "bribe"; lines:
# data/guards.json GUARD_LINES shakedown / bribed / warn. Peace per player. Test: test/guard_bribe_test.gd.
class_name GuardBribe
extends Node

const GameData := preload("res://scripts/game_data.gd")
const Hud := preload("res://scripts/npc/bribe_hud.gd")

var brains: Array[GuardBrain] = []   # every brain of the place
var rules: Dictionary
var gs: Node                         # the save that pays (the host's); a test sets its own
var offers := {}    # player instance id -> {"player", "talk": [brains, the speaker first], "left"}
var bought := {}    # player instance id -> {"player", "left"}: the bought peace (not the one after cuffs)
var refused := {}   # brain -> {player instance id}: he ran from this one, only cuffs now

static func create(rules_: Dictionary, brains_: Array[GuardBrain]) -> GuardBribe:
	var m := GuardBribe.new()
	m.name = "Bribe"
	m.rules = rules_
	m.brains = brains_
	for b in brains_:
		b.bribe = m
	return m

func _ready() -> void:
	if gs == null:
		gs = get_node_or_null("/root/GameState")

func price() -> int:
	return int(rules["price"])

func is_taker(b: GuardBrain) -> bool:
	return b.guard.variant in rules["takers"]

## Where the PLAYER stands decides (any height).
func no_bribe(pos: Vector3) -> bool:
	for r: Dictionary in rules["noBribe"]:
		if pos.x >= float(r["x0"]) and pos.x <= float(r["x1"]) and pos.z >= float(r["z0"]) and pos.z <= float(r["z1"]):
			return true
	return false

## `b` has `p` in reach. True: no cuffs now, he talks. False: the normal cuffing.
func take_catch(b: GuardBrain, p: Node3D) -> bool:
	var id := p.get_instance_id()
	var may: bool = is_taker(b) and not _refused(b, id) and not no_bribe(p.global_position) and _there(p)
	if offers.has(id):
		if may:
			_join(offers[id], b)
			return true
		_drop(id, b)   # somebody else cuffs him: the offer is gone
	if not may or float(gs.state["money"]) < price():
		_end_bought(id, false)   # cuffs: what was bought is over, the peace after cuffs takes its place
		return false
	offers[id] = {"player": p, "talk": [], "left": float(rules["window"])}
	_join(offers[id], b)
	_say(b, "shakedown")
	_tell(p, "offer", float(rules["window"]))
	return true

## `p` pays. Everything is checked here: a live offer, his distance, the money.
func pay(p: Node3D) -> bool:
	var id := p.get_instance_id()
	if not offers.has(id):
		return false
	var speaker: GuardBrain = offers[id]["talk"][0]
	if speaker.state != "shakedown" or not _there(p) or no_bribe(p.global_position) or _away(speaker, p) \
			or float(gs.state["money"]) < price():
		return false
	gs.state["money"] = float(gs.state["money"]) - price()
	gs.save_game()
	_tell(p, "offerOver")
	offers.erase(id)
	var secs := float(rules["peace"])
	bought[id] = {"player": p, "left": secs}
	for b in brains:
		if is_taker(b):
			b.leave_alone(p, secs)
			_forget(b, p)
			var dog := b.guard.get_node_or_null("Dog")
			if dog != null:
				dog.call("leave_alone", p, secs)
	_say(speaker, "bribed")
	_tell(p, "peace", secs)
	return true

# What he made of `p` at his last look is older than the deal: without this he shines his torch at the man who has just
# paid him, until the next look.
func _forget(b: GuardBrain, p: Node3D) -> void:
	if not b.best.is_empty() and is_same(b.best["player"], p):
		b.best = {}
		b._results.clear()
		b.spot = 0.0
		b.hear = 0.0

func _physics_process(dt: float) -> void:
	tick(dt)

func tick(dt: float) -> void:
	for b: GuardBrain in refused.keys():
		if b.state == "patrol":   # he has given up and is back on his beat
			refused.erase(b)
	for id: int in offers.keys():
		if offers.has(id):
			_tick_offer(id, dt)
	for id: int in bought.keys():
		var e: Dictionary = bought[id]
		e["left"] = float(e["left"]) - dt
		if not is_instance_valid(e["player"]):
			bought.erase(id)
		elif float(e["left"]) <= 0.0 or no_bribe((e["player"] as Node3D).global_position):
			_end_bought(id, true)

func _tick_offer(id: int, dt: float) -> void:
	var o: Dictionary = offers[id]
	if not is_instance_valid(o["player"]) or not _there(o["player"]):
		_drop(id)
		return
	var p: Node3D = o["player"]
	var talk: Array = o["talk"]
	for b: GuardBrain in talk.duplicate():
		if b.state == "stagger":   # a bottle: the talk is over, for his mates too
			_refuse(o, id)
			_drop(id, null, false)
			for other: GuardBrain in talk:
				if other.state == "shakedown":
					other._enter_chase(p)
			return
		if b.state != "shakedown" or b._target != p:
			talk.erase(b)
	if talk.is_empty():
		_drop(id)
		return
	var speaker: GuardBrain = talk[0]
	if no_bribe(p.global_position):
		_drop(id, null, false)
		for b: GuardBrain in talk:
			if b.state != "shakedown":
				continue   # the first one has him: the rest were sent home by his catch
			var d := p.global_position - b.guard.global_position
			if Vector2(d.x, d.z).length() <= float(b.cfg["catchDistance"]) and absf(d.y) < 1.5:
				b._catch(p)
			else:
				b._enter_chase(p)
		return
	if _away(speaker, p):
		_refuse(o, id)
		_drop(id, null, false)
		for b: GuardBrain in talk:
			b._enter_chase(p)
		return
	o["left"] = float(o["left"]) - dt
	if float(o["left"]) <= 0.0:
		_refuse(o, id)
		_drop(id, speaker)
		speaker._catch(p)
		return
	for b: GuardBrain in talk:
		var at := p.global_position + Vector3(0.0, 1.0, 0.0)
		b._turn_toward_point(p.global_position, dt)
		b._look_point = at
		b.guard.model.look_at_point(at)

func _join(o: Dictionary, b: GuardBrain) -> void:
	var p: Node3D = o["player"]
	(o["talk"] as Array).append(b)
	b._target = p
	b._about = p
	b._looking = true
	b._look_point = p.global_position + Vector3(0.0, 1.0, 0.0)
	b.spot = 0.0
	b.hear = 0.0
	b.guard.stop()
	b.guard.velocity = Vector3.ZERO   # from a flat-out run he would slide 2 m on, through a friend (who is no body here)
	b.guard.model.play("idle")
	b.set_state("shakedown")
	var dog := b.guard.get_node_or_null("Dog")
	if dog != null:
		dog.call("call_back")   # nobody is bitten while they talk

# Takes the offer off the table. `but` stays where he is (he is about to cuff); the others go back to their beat
# unless the caller moves them itself.
func _drop(id: int, but: GuardBrain = null, send_back := true) -> void:
	var o: Dictionary = offers[id]
	offers.erase(id)
	if is_instance_valid(o["player"]):
		_tell(o["player"], "offerOver")
	if send_back:
		for b: GuardBrain in o["talk"]:
			if b != but and b.state == "shakedown":
				b._go_back(false)

func _end_bought(id: int, lift: bool) -> void:
	if not bought.has(id):
		return
	var p: Node3D = bought[id]["player"]
	bought.erase(id)
	_tell(p, "peaceOver")
	if not lift:
		return
	var near: GuardBrain = null
	var best := float((GameData.load_data("cuffing")["CUFFED"] as Dictionary)["speech"]["range"])   # within earshot
	for b in brains:
		if not is_taker(b):
			continue
		b.peace.erase(id)
		var dog := b.guard.get_node_or_null("Dog")
		if dog != null:
			(dog.get("peace") as Dictionary).erase(id)
		var d := b.guard.global_position.distance_to(p.global_position)
		if d <= best:
			best = d
			near = b
	if near != null and _there(p):
		_say(near, "warn")

func _refuse(o: Dictionary, id: int) -> void:
	for b: GuardBrain in o["talk"]:
		if not refused.has(b):
			refused[b] = {}
		refused[b][id] = true

func _refused(b: GuardBrain, id: int) -> bool:
	return refused.has(b) and (refused[b] as Dictionary).has(id)

func _away(b: GuardBrain, p: Node3D) -> bool:
	var d := p.global_position - b.guard.global_position
	return Vector2(d.x, d.z).length() > float(rules["giveUpDistance"]) or absf(d.y) >= 1.5

# Still in the game and able to answer: not gone, silent, knocked out, leaving, cuffed or stopped by a screen.
func _there(p: Node3D) -> bool:
	if not p.is_inside_tree() or not p.can_process() or GuardBrain.is_cuffed(p) or p.get("frozen") == true:
		return false
	if p.has_method("is_sensed") and not p.call("is_sensed"):
		return false
	if not GuardBrain._is_stand_in(p) and not brains.is_empty():
		var raid := brains[0]._find_raid()
		if raid != null and raid.get("_leaving") == true:
			return false
	return true

func _say(b: GuardBrain, key: String) -> void:
	var k := GuardDuo.LINE_KEYS.find(key)
	var all: Array = GameData.load_data("guards")["GUARD_LINES"][key]
	var n := randi() % all.size()
	b.say_line(GuardDuo.line(b.guard.variant, k, n), k, n)

# The HUD of the one it concerns: ours here, a friend's through his stand-in (net_guards.gd).
func _tell(p: Node3D, what: String, seconds := 0.0) -> void:
	if GuardBrain._is_stand_in(p):
		if p.has_method("bribe_news"):
			p.call("bribe_news", what, seconds, price())
		return
	var hud := Hud.of(p)
	hud.on_pay = pay.bind(p)
	hud.news(what, seconds, price())
