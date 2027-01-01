# One raid in one place (port of src/raid/raidTimer.js + driveHome/failRaid in raidLocation.js). Every ending but a
# knock-out drives home, which takes as long as the way out did (#1304: the world clock, the loading screen).
# Placed by bake_place.gd into every place that has "raid": true in data/place_setup.json. It
#  - counts the raid down from the moment the place loads (depot: RAID.realMinutes 15 min, else RAID.seconds) and shows it on your own
#    watch (raid_watch.gd, #676: hold a key, near the end the arm comes up by itself),
#  - parks the vehicle at the exit (the place's PlaceDoor stands on it, so "[E] Wsiądź..." sits on the car),
#  - on time up takes round(bag * RAID.failDropShare) random pieces out of the bag, goes home and says what was lost,
#  - on a clean exit (PlaceDoor calls leave_clean()) goes home with the full bag and says what it brought.
# The bag itself is GameState.state["bag"]; going to the cellar leaves it as it is, "Rozpakuj torbę" empties it into the stash.
# The tree pauses in menus and windows, so the timer pauses too. Debug build: F7 = 10 s left.
extends Node3D

const PaletteScript := preload("res://scripts/palette.gd")
const RadioKnows := preload("res://scripts/radio_knows.gd")
const GameData := preload("res://scripts/game_data.gd")
const VehicleScript := preload("res://scripts/raid_vehicle.gd")

@export var place_id := ""
@export var vehicle_kind := "car"       # "car" (Łada) or "bike"
@export var vehicle_position := Vector3.ZERO
@export var vehicle_yaw_deg := 0.0
@export var vehicle_collider := true   # false where the exported place already has an invisible box there (depot)

var remaining := 0.0        # real seconds left
var running := false
var _warned := false
var _leaving := false
var watch: RaidWatch
const RaidWatch := preload("res://scripts/raid_watch.gd")
const WorldClock := preload("res://scripts/world_clock.gd")
const NightGate := preload("res://scripts/night_gate.gd")
const CuffPropsScript := preload("res://scripts/cuff_props.gd")
const Knockout := preload("res://scripts/knockout.gd")
const PickupSpawner := preload("res://scripts/pickup_spawner.gd")
const ScrapCart := preload("res://scripts/scrap_cart.gd")
const PlacesScript := preload("res://scripts/places.gd")  # home_id
var _gs: Node
var dawn_deadline := -1.0   # abs game minutes (night_gate.gd) when this night-only raid must be over; -1 = none
var _dawn_warned := false
var _edge: TextureRect      # dark vignette at the screen edges, lightens with the dawn (#431)
var _edge_timer := 0.0

# ---- numbers and rules (static, so the test can use them without a scene) ----

static func duration_for(place: String) -> float:
	var raid: Dictionary = GameData.load_data("raid")["RAID"]
	var real: Dictionary = raid.get("realMinutes", {})
	if real.has(place):
		return float(real[place]) * 60.0
	return float(raid["seconds"])

static func warn_seconds() -> float:
	return float(GameData.load_data("godot_tuning").get("raidWarnSeconds", 60))

static func clock_text(seconds: float) -> String:
	var s := maxi(0, ceili(seconds))
	return "%d:%02d" % [s / 60, s % 60]

# Takes round(pieces * share) random pieces out of the bag (as bag.dropShare in JS). Returns the lost item ids.
static func lose_share(gs: Node, share: float) -> Array:
	var bag: Array = gs.state["bag"]
	var lose := mini(bag.size(), roundi(bag.size() * share))
	var lost: Array = []
	for i in lose:
		lost.append(gs.bag_remove_at(randi() % bag.size()))
	return lost

# "Świt. Musiałeś uciekać. Zgubiłeś po drodze: ..." after a raid that went wrong.
static func lost_text(head: String, lost: Array) -> String:
	return "%s. Na szczęście nic nie niosłeś." % head if lost.is_empty() \
		else "%s. Zgubiłeś po drodze: %s" % [head, names_text(lost)]

static var as_player := false  # only the quit test: a script that plays the part of a real player

# Every tool and test is a script run with -s, which makes it the main loop itself; the game's main loop has no script.
static func tool_run() -> bool:
	return not as_player and Engine.get_main_loop().get_script() != null

# The save remembers that a raid is on ("" = none), so closing the game is not a free way out (#1207). Not for a guest:
# his unfinished haul is gone anyway (#1038), and what he wrote here would be sent into the host's save.
# A tool run marks nothing, so no later save of it can carry the mark into the player's file.
# Saved at once (a killed game gets no chance to later), but never over a save that was not loaded: a sample started
# from the editor has a fresh state.
static func mark_raid(gs: Node, place: String) -> void:
	if gs.net_guest or (place != "" and tool_run()):
		return
	gs.state["raidOn"] = place
	if gs.owns_file or not gs.has_save():
		gs.save_game()

# At launch (places.gd), or on joining a friend (net_state.gd): a raid still marked means it was walked out of. It costs
# what the dawn costs (share of the bag, the cart's load), once. Returns the note to show, "" when there was no raid.
static func settle_quit(gs: Node) -> String:
	var place := String(gs.state["raidOn"])
	if place == "":
		return ""
	var lost := lose_share(gs, float(GameData.load_data("raid")["RAID"]["failDropShare"]))
	ScrapCart.forget(gs, place)
	WorldClock.advance(gs, NetRaid.home_minutes(place, gs))  # closing the game is no quicker way home (#1304)
	mark_raid(gs, "")  # saves: the time is spent and the mark gone together, so it is paid once
	RadioKnows.record(gs, place, gs.state["bag"])
	gs.save_game()
	return lost_text("Wyszedłeś w środku wyprawy", lost)

# "2× Medal, Przedłużacz" in the order the pieces were first lost.
static func names_text(ids: Array) -> String:
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	var counts: Dictionary = {}
	for id in ids:
		counts[id] = int(counts.get(id, 0)) + 1
	var parts: Array = []
	for id in counts:
		var nm := String(items[id]["name"])
		parts.append(nm if counts[id] == 1 else "%d× %s" % [counts[id], nm.to_lower()])
	return ", ".join(parts)

# What came home on the cart in a joint raid (#852), for everyone who was on it: added to the note that waits for
# the arrival (`away`), or said at once when he is home already.
static func cart_note(places: Node, ids: Array, away: bool) -> void:
	var text := "Na wózku przyjechało: %s" % names_text(ids)
	RadioKnows.add(places.get_node("/root/GameState"), ids)  # a joint raid's cart goes past the bag (#1134)
	if away:
		places.pending_note = text if places.pending_note == "" else "%s\n%s" % [places.pending_note, text]
	else:
		places.show_note(text, 4.0)

static func brought_text(count: int, kg: float) -> String:
	if count == 0:
		return "Wróciłeś z pustą torbą."
	var word := "rzecz" if count == 1 else "rzeczy"
	return "Przywiozłeś: %d %s · %s kg" % [count, word, String.num(snappedf(kg, 0.1), 1).replace(".", ",")]

# ---- the node ----

func _ready() -> void:
	name = "RaidRun"
	_gs = get_node("/root/GameState")
	_build_vehicle()
	_build_edge()
	remaining = duration_for(place_id)
	dawn_deadline = NightGate.dawn_deadline(place_id, NightGate.abs_now(_gs))
	_dawn_warned = false
	_update_edge()
	running = true
	mark_raid(_gs, place_id)
	watch = RaidWatch.new()
	watch.name = "RaidWatch"
	watch.run = self
	add_child(watch)
	move_child(watch, 0)   # under the words of the HUD, which share its layer

func _process(delta: float) -> void:
	if not running:
		return
	remaining -= delta
	if not _warned and remaining <= warn_seconds():
		_warned = true
		_show_note("Zaraz świta — wracaj do auta" if vehicle_kind == "car" else "Zaraz świta — wracaj na rower", 3.5)
	_edge_timer -= delta
	if _edge_timer <= 0.0:
		_edge_timer = 0.5
		_update_edge()
	if dawn_deadline >= 0.0:
		var left := dawn_deadline - NightGate.abs_now(_gs)
		if not _dawn_warned and left <= float(GameData.load_data("raid")["RAID"]["warnMinutes"]):
			_dawn_warned = true
			_show_note("Świta — wracaj do auta" if vehicle_kind == "car" else "Świta — wracaj na rower", 3.5)
		if left <= 0.0:
			time_up("dawn")
			return
	if remaining <= 0.0:
		time_up()

func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if k.pressed and not k.echo and k.physical_keycode == KEY_F7:
		set_remaining(float(GameData.load_data("godot_tuning").get("raidDebugSeconds", 10)))

# Real seconds until you have to go home: the raid's own timer, or the dawn when that comes first (a place open only at night).
func time_left() -> float:
	if dawn_deadline < 0.0:
		return remaining
	return minf(remaining, (dawn_deadline - NightGate.abs_now(_gs)) / WorldClock.minutes_per_second())

# Debug and tests: jump the timer. A value above the warning time lets the warning fire again.
func set_remaining(seconds: float) -> void:
	remaining = seconds
	_warned = seconds <= warn_seconds() and _warned
	watch.rewind(time_left())

func stop() -> void:
	running = false

# The player walked to the vehicle and pressed E: keep everything. Called by PlaceDoor before it changes the place.
# Returns true when a joint raid took over (the waiting screen is up): then the caller must not go home itself.
func leave_clean() -> bool:
	if _leaving:
		return false
	_leaving = true
	running = false
	_end_cart(true)  # a cart standing at the exit: its load comes home with the bag (#850)
	_set_pending_note(brought_text((_gs.state["bag"] as Array).size(), _gs.bag_weight()))
	return _net_finish("clean")

# Time is up: part of the bag stays behind, then home.
func time_up(reason := "time") -> void:
	if _leaving:
		return
	var places := get_node_or_null("/root/Places")
	if places != null and places.fading:
		return  # a door fade is already running; the bag is kept
	_leaving = true
	running = false
	_end_cart(false)
	var lost := lose_share(_gs, float(GameData.load_data("raid")["RAID"]["failDropShare"]))
	var head := "Świt. Musiałeś uciekać" if reason == "dawn" else "Czas minął"
	_set_pending_note(lost_text(head, lost))
	if places != null and not _net_finish("time"):
		places.go_home()

# The raid is over: the cart pays out (clean exit, cart at the exit) or does not; next raid it is back by the vehicle.
func _end_cart(collect: bool) -> void:
	var cart := ScrapCart.of(self)
	if cart != null:
		cart.finish_raid(vehicle_position, collect)

func _lose_cart() -> void:
	var cart := ScrapCart.of(self)
	if cart != null:
		cart.lose_load()
		cart.finish_raid(vehicle_position, false)

# A guard cuffed you (guard_brain.gd, #241): the raid goes on. Everything in the bag is taken and gone for good (#1117; a
# place with a crate, cuff_props.gd, would keep it there: none has one now) and you stay cuffed until you pick the lock.
func cuffed(player: Node) -> void:
	if _leaving:
		return
	var crate := get_tree().get_first_node_in_group("cuff_stash")
	var taken := CuffPropsScript.confiscate(_gs, "" if crate == null else String(crate.get("place_id")))
	if crate != null:
		crate.call("refresh")
	var cart := ScrapCart.of(self)
	if cart != null:
		cart.cuffed_player()  # caught with it: what was on the cart is gone (#850, #965)
	var cuffs: Node = null if player == null else player.get_node_or_null("Cuffs")
	if cuffs != null:
		cuffs.call("put_on")
	_show_note("Zakuli cię." if taken.is_empty() else "Zabrali ci: %s" % names_text(taken), 4.0)
	_gs.save_game()

# The old ending (part of the bag stays behind, then home). Guards no longer use it; kept for the joint raid's "caught" outcome.
func caught() -> void:
	if _leaving:
		return
	var places := get_node_or_null("/root/Places")
	if places != null and places.fading:
		return  # a door fade is already running; the bag is kept
	_leaving = true
	running = false
	_lose_cart()
	var lost := lose_share(_gs, float(GameData.load_data("raid")["RAID"]["failDropShare"]))
	var text := "Złapali cię. Na szczęście nic nie niosłeś." if lost.is_empty() \
		else "Złapali cię. Zabrali ci: %s" % names_text(lost)
	_set_pending_note(text)
	if places != null and not _net_finish("caught"):
		places.go_home()

# Your legs and arms gave out (#765, player_health.gd): the heaviest part of the bag stays where you fell, and your raid
# ends the way caught() ends it (in a joint raid the others play on).
func knocked_out(player: Node3D) -> void:
	if _leaving:
		return
	var places := get_node_or_null("/root/Places")
	if places != null and places.fading:
		return  # a door fade is already running; the bag is kept
	_leaving = true
	running = false
	_lose_cart()
	var lost := _leave_behind(player)
	mark_raid(_gs, "")  # paid here: quitting during the fade must not cost a second share
	_gs.state["place"] = PlacesScript.home_id  # quitting during the fade must not put you back in the raid
	_gs.save_game()
	Knockout.play(player, lost, func(note: String) -> bool:
		_set_pending_note(note)
		return _net_finish("caught", false))  # the night he lay there includes the way home

# Heaviest pieces first until the data's share of the bag's weight is gone. They lie where you fell, to be picked up on
# a later visit (the same "dropped" list as throwing things out of the bag); a place without floor items just loses them.
func _leave_behind(player: Node3D) -> Array:
	var kg_left: float = _gs.bag_weight() * float(GameData.load_data("health")["KNOCKOUT"]["bagWeightShare"])
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	var spawner: Node = null
	for n in get_parent().find_children("*", "Node3D", true, false):
		if n.get_script() == PickupSpawner:
			spawner = n
			break
	var lost: Array = []
	while kg_left > 1e-6 and not (_gs.state["bag"] as Array).is_empty():
		var bag: Array = _gs.state["bag"]
		var heaviest := 0
		for i in bag.size():
			if float(items[bag[i]]["weightKg"]) > float(items[bag[heaviest]]["weightKg"]):
				heaviest = i
		var id := String(bag[heaviest])
		kg_left -= float(items[id]["weightKg"])
		lost.append(id)
		if spawner == null:
			_gs.bag_remove_at(heaviest)
			continue
		# A small ring round your feet, so the pieces do not lie inside each other.
		var at := player.global_position + Vector3(0.5, 0.0, 0.0).rotated(Vector3.UP, lost.size() * 2.4)
		spawner.spawn_dropped(_gs.bag_drop(heaviest, spawner.place_id, at))
	return lost

# Online, a joint raid (net_raid.gd) may keep me on a waiting screen until my friends are done: true = it did.
func _net_finish(outcome: String, drives := true) -> bool:
	var net := get_node_or_null("/root/Net")
	# Before mark_raid, which saves: quitting during the fade is then no shortcut. Not on a joint raid: the host moves
	# the clock when the last one is out (net_raid.gd), now it would bring the friends' dawn.
	if drives and (net == null or not net.online or net.raid.raid_place == ""):
		_drive_home()
	# Every ending passes here, after its losses: the bag is what really came home (the radio may name it, #1134).
	RadioKnows.record(_gs, place_id, _gs.state["bag"])
	mark_raid(_gs, "")
	return net != null and net.online and net.raid.finish(outcome, remaining)

# The way home: on the clock now, and on the loading screen that follows (places.gd).
func _drive_home() -> void:
	var minutes := NetRaid.home_minutes(place_id, _gs)
	WorldClock.advance(_gs, minutes)
	var places := get_node_or_null("/root/Places")
	if places != null:
		places.way_home = minutes

func _set_pending_note(text: String) -> void:
	var places := get_node_or_null("/root/Places")
	if places != null:
		places.pending_note = text
	last_note = text

var last_note := ""

func _show_note(text: String, seconds: float) -> void:
	var places := get_node_or_null("/root/Places")
	if places != null:
		places.show_note(text, seconds)

# ---- looks ----

func _build_vehicle() -> void:
	var body := StaticBody3D.new()
	body.name = "Vehicle"
	body.position = vehicle_position
	body.rotation.y = deg_to_rad(vehicle_yaw_deg)
	add_child(body)
	body.add_child(VehicleScript.build(vehicle_kind))
	if not vehicle_collider:
		return
	var sz: Vector3 = VehicleScript.size(vehicle_kind)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = sz
	shape.shape = box
	shape.position.y = sz.y * 0.5
	body.add_child(shape)

# Radial vignette: clear in the middle, dark at the edges. Alpha follows the night (see _update_edge).
func _build_edge() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1  # under the HUD (layer 2)
	add_child(layer)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(PaletteScript.FOG_DEPOT, 0.0), Color(PaletteScript.FOG_DEPOT, 0.0), PaletteScript.FOG_DEPOT])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	_edge = TextureRect.new()
	_edge.texture = tex
	_edge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_edge.stretch_mode = TextureRect.STRETCH_SCALE
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_edge)

func _update_edge() -> void:
	if _edge == null:
		return
	var dl := NightGate.daylight(int(_gs.state["day"]), float(_gs.state["minutes"]))
	_edge.modulate.a = (1.0 - dl) * float(GameData.load_data("raid")["RAID"]["nightEdge"])
