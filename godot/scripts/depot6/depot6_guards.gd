# Depot 6: spawns the patrolling guards (#538) from data/depot6/guards.json once the walkable mesh is baked
# (Depot6Nav, #535). The builder starts it with one line; it adds itself as the node "Guards". Turn guards off or down to one
# in the json ("enabled", "count"). The guards themselves: scripts/npc/guard_patrol.gd.
class_name Depot6Guards
extends Node

const GameData := preload("res://scripts/game_data.gd")
const Places := preload("res://scripts/depot6/depot6_guard_places.gd")
const Entries := preload("res://scripts/depot6/depot6_entries.gd")

signal spawned

var guards: Array[GuardPatrol] = []
var brains: Array[GuardBrain] = []   # one per guard on the host (#539, scripts/npc/guard_brain.gd); "brain": false in guards.json = guards only walk
var duos: Array[GuardDuo] = []   # host only: an entry with "follows" trails that guard (#1105, scripts/npc/guard_duo.gd)
var done := false   # spawning is finished (also true when guards are off), read by the test
var dogs: Array[DogBrain] = []   # a dog at the heel of some of them (#542, scripts/npc/dog_brain.gd): chance per guard from data/dog.json, "dogChance" in guards.json overrides
var place_id := "depot"   # the travel id a joint raid goes by (as depot6_doors.gd)
var bribe: GuardBribe   # host only: Kaban's and Suchar's open hand (#1117, scripts/npc/guard_bribe.gd)
var alertness: Depot6Alertness   # how awake the whole crew is (#1131); a guest's only shows the host's level
var net_guards: Node = null   # tests put their own NetGuards here
var _draw_end := 0.0
var _draw_margin := 0.0
# For the test: >= 0 replaces the chance, dog_seed >= 0 makes the roll repeatable (the dice of one raid).
static var dog_chance_override := -1.0
static var dog_seed := -1
# The same for the places (#1117): place_seed >= 0 repeats one raid's draw; roll_places = false keeps everybody on his own
# "route" (tests and measurements that need the men at known spots).
static var place_seed := -1
static var roll_places := true
var places: Dictionary = {}   # guard id -> the id of the place he drew (host only)

# `builder` = the depot6 builder (it owns `nav`).
func start(builder: Node3D) -> void:
	name = "Guards"
	builder.add_child(self)
	var cfg := GameData.load_data("depot6/guards")
	var nav: Depot6Nav = builder.nav
	if bool(cfg.get("enabled", true)) and int(cfg.get("count", 99)) > 0:
		if not nav.ready_ok:
			await nav.nav_ready   # baked on a worker thread, about a second
		if nav.ready_ok:
			var list: Array = cfg.get("guards", [])
			var n := mini(int(cfg.get("count", list.size())), list.size())
			var rng := RandomNumberGenerator.new()
			if dog_seed >= 0:
				rng.seed = dog_seed
			else:
				rng.randomize()
			var chance := dog_chance_override if dog_chance_override >= 0.0 else float(cfg.get("dogChance", float(GameData.load_data("dog")["DOG"]["chance"])))
			# Guards and dogs stop being drawn past the fog, at the same distance as the map zones (#594).
			var streaming: Dictionary = GameData.load_data("depot6/shells")["streaming"]
			_draw_end = float(streaming["range"])
			_draw_margin = float(streaming["margin"])
			# Only the host thinks and moves the guards (single-player counts as the host); a client copies them (net_guards.gd).
			var host := not multiplayer.has_multiplayer_peer() or multiplayer.is_server()
			list = list.slice(0, n)
			if host and roll_places:
				var place_rng := RandomNumberGenerator.new()   # its own, so the dog dice do not shift
				if place_seed >= 0:
					place_rng.seed = place_seed
				else:
					place_rng.randomize()
				list = Places.draw(list, _from_entry(cfg, builder.get("entry_id")), place_rng)
				for def: Dictionary in list:
					if def.has("poi"):
						places[String(def["id"])] = def["poi"]
			for i in n:
				var g := GuardPatrol.create(list[i], cfg["tuning"], bool(cfg.get("night", true)))
				add_child(g)
				guards.append(g)
				g.model.set_draw_range(_draw_end, _draw_margin)
				g.drive_enabled = host
				if host and bool(cfg.get("brain", true)):
					brains.append(GuardBrain.attach(g))
				# Rolled for every guard, so the dice do not depend on who has a brain; a client gets the host's dogs (add_dog).
				if DogBrain.roll(chance, rng) and host and bool(list[i].get("dog", true)):
					add_dog(i)
			_pair_up(list)
			if cfg.has("bribe") and not brains.is_empty():
				bribe = GuardBribe.create(cfg["bribe"], brains)
				add_child(bribe)
			if not host or not brains.is_empty():
				alertness = Depot6Alertness.create(self, host)
				add_child(alertness)
		else:
			push_warning("Depot6Guards: no walkable mesh, no guards")
	var net := NetGuards.shared(self)
	if net != null:
		net.arrived(self)
	done = true
	spawned.emit()

# A pair needs both brains; without them (a guest, "brain": false) the follower just stands at his start.
func _pair_up(list: Array) -> void:
	for i in guards.size():
		var lead := String(list[i].get("follows", ""))
		for g in guards:
			var young := g.get_node_or_null("Brain") as GuardBrain
			var old := guards[i].get_node_or_null("Brain") as GuardBrain
			if g.guard_id == lead and young != null and old != null:
				var duo := GuardDuo.create(young, old)
				add_child(duo)
				duos.append(duo)

## Gives guard i his dog: the host by the roll above, a client because the host's guard has one.
func add_dog(i: int) -> DogBrain:
	var dog := DogBrain.attach(guards[i])
	dog.set_draw_range(_draw_end, _draw_margin)
	dogs.append(dog)
	return dog

# "Nobody starts near where you come in" counts from this trip's entry (#1157). A copy: the GameData cache stays as it is.
static func _from_entry(cfg: Dictionary, entry_id: Variant) -> Dictionary:
	var entry := {} if entry_id == null else Entries.find(entry_id)   # null: a test's stand-in builder
	if entry.is_empty():
		return cfg
	var out := cfg.duplicate()
	out["places"] = (cfg["places"] as Dictionary).duplicate()
	out["places"]["entry"] = entry["player"]
	return out
