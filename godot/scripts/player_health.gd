# Your legs and arms (#762, first stage of #155): a child of the Player named "Health" (player.gd).
# Each zone has its own HP in GameState.state["health"] (a missing zone is full, so a new game heals everything).
# Saved, and each player keeps their own in a room (net_state.gd). Damage beyond what a zone has left goes to the other one.
# No numbers on screen: one short caption at the moment of injury, the rest is felt in how you move.
# Numbers: data/health.json. Test: test/fall_health_test.gd.
extends Node

const GameData := preload("res://scripts/game_data.gd")
const Caption := preload("res://scripts/world_caption.gd")
const Sfx := preload("res://scripts/sfx.gd")
const LimpSound := preload("res://scripts/limp_sound.gd")
const Knockout := preload("res://scripts/knockout.gd")

enum Level { HEALTHY, HURT, BAD }

var _cfg: Dictionary
var _caption: Caption
var _caption_left := 0.0
var using := ""                  # medicine being applied (#771), "" = none
var _use_left := 0.0
var _use_time := 0.0
var _use_from := Vector3.ZERO    # where you stood: moving away from it interrupts
var _breath: AudioStreamPlayer
var _holds := {}                 # who has hold of you (instance id -> share of speed left): a biting dog (#770)
var _bite_told := false          # "a dog bit you" is said once
var grunts := 0   # hard landings that hurt enough to hear (the test reads it: no sound card in --headless)

func _init() -> void:
	_cfg = GameData.load_data("health")

func _state() -> Node:
	return get_node("/root/GameState")

func max_hp(zone: String) -> float:
	return float(_cfg["ZONES"][zone])

func hp(zone: String) -> float:
	var saved: Dictionary = _state().state["health"]
	return clampf(float(saved.get(zone, max_hp(zone))), 0.0, max_hp(zone))

# What the body obeys: vodka (#786) mutes the legs for a while. How hurt they really are: wound_level().
func level(zone: String) -> Level:
	return Level.HEALTHY if zone == "legs" and relieved() else wound_level(zone)

func wound_level(zone: String) -> Level:
	var share := hp(zone) / max_hp(zone)
	if share <= float(_cfg["STATE"]["badAt"]):
		return Level.HURT if zone == "legs" and splinted() else Level.BAD  # a splint (#785): as hurt, not bad
	return Level.HURT if share < float(_cfg["STATE"]["hurtBelow"]) else Level.HEALTHY

func splinted() -> bool:
	return bool((_state().state["health"] as Dictionary).get("splint", false))

# What hurt legs leave of your speed (walking, running, crouching, sliding).
func speed_factor() -> float:
	return (1.0 - float(_cfg["LEGS"]["slowPerLevel"]) * level("legs")) * hold_factor()

# Something has hold of you (#770): `factor` of your speed is left until let_loose(). Two holders: the slower one counts.
func held(holder: Object, factor: float) -> void:
	_holds[holder.get_instance_id()] = factor

func let_loose(holder: Object) -> void:
	_holds.erase(holder.get_instance_id())

func hold_factor() -> float:
	var f := 1.0
	for id: int in _holds.keys():
		if is_instance_id_valid(id):
			f = minf(f, float(_holds[id]))
		else:
			_holds.erase(id)
	return f

# A bite in the leg (#770): `line` the first time, after that you know what it is.
func bitten(amount: float, line: String) -> void:
	hurt("legs", amount, false)
	if not _bite_told:
		_bite_told = true
		_say(line)

# Bad legs cannot throw themselves into a slide at all.
func can_slide() -> bool:
	return level("legs") < int(_cfg["LEGS"]["noSlideFromLevel"])

# The rest of a limp (#763, data/health.json LIMP: one value per leg level).
func _limp(key: String) -> float:
	return float((_cfg["LIMP"][key] as Array)[level("legs")])

# How much louder your footfalls are to a guard (player_stealth.gd).
func noise_factor() -> float:
	return _limp("noise") * _drink_value("noise", 1.0)

# ---- vodka (#786, data/health.json PAINKILLER) ----
# Kept in the health dictionary ({left, hangover, drinks}): saved and per player like the HP.

func _drink() -> Dictionary:
	return (_state().state["health"] as Dictionary).get("vodka", {}) as Dictionary

func drinks() -> int:
	return int(_drink().get("drinks", 0))

func relieved() -> bool:
	return float(_drink().get("left", 0.0)) > 0.0

func hungover() -> bool:
	return float(_drink().get("hangover", 0.0)) > 0.0

# A value by the number of drinks, only while the drink lasts.
func _drink_value(key: String, sober: float) -> float:
	if not relieved():
		return sober
	var list := _cfg["PAINKILLER"][key] as Array
	return float(list[clampi(drinks(), 1, list.size()) - 1])

func sway_deg() -> float:
	return _drink_value("swayDeg", 0.0)

func sway_dip_m() -> float:
	return _drink_value("swayDipM", 0.0)

func spread_deg() -> float:
	return _drink_value("spreadDeg", 0.0)

# How many times longer your breath takes to come back (player.gd): 30 % slower = 1 / 0.7.
func breath_time_factor() -> float:
	return 1.0 / (1.0 - float(_cfg["PAINKILLER"]["hangoverBreath"])) if hungover() else 1.0

func _drink_tick(delta: float) -> void:
	var v := _drink()
	if v.is_empty():
		return
	if float(v.get("left", 0.0)) > 0.0:
		v["left"] = maxf(0.0, float(v["left"]) - delta)
		if float(v["left"]) == 0.0:
			var list := _cfg["PAINKILLER"]["hangoverSeconds"] as Array
			v["hangover"] = float(list[clampi(drinks(), 1, list.size()) - 1])
			_state().save_game()
	else:
		v["hangover"] = float(v.get("hangover", 0.0)) - delta
		if float(v["hangover"]) <= 0.0:
			(_state().state["health"] as Dictionary).erase("vodka")
			_state().save_game()

func _can_painkiller(item: Dictionary) -> bool:
	return not relieved() or drinks() < (_cfg[item["block"]]["spreadDeg"] as Array).size()

func _apply_painkiller(item: Dictionary) -> String:
	var more := relieved()   # a drink on top: no more relief, no more time, only more cost
	var block: Dictionary = _cfg[item["block"]]
	var left := float(_drink().get("left", 0.0)) if more else float(block["seconds"])
	var count := mini(drinks() + 1, (block["spreadDeg"] as Array).size())
	_state().state["health"]["vodka"] = {"left": left, "hangover": 0.0, "drinks": count}
	return String(item["nothing" if more else "done"])

# The jump's height is the share in the data; the take-off speed goes with its square root.
func jump_speed_factor() -> float:
	return sqrt(_limp("jumpHeight"))

func climb_time_factor() -> float:
	return _limp("climbTime")

func can_sprint() -> bool:
	return level("legs") < int(_cfg["LIMP"]["noSprintFromLevel"])

# Legs and arms together nearly gone: you hear your own breath and heart.
func very_low() -> bool:
	return hp("legs") + hp("arms") < float(_cfg["LIMP"]["lowTotal"])

# ---- hurt arms (#766, data/health.json ARMS: one value per arm level) ----

func _arm(key: String) -> float:
	return float((_cfg["ARMS"][key] as Array)[level("arms")])

# Degrees the hands and the torch tremble (fp_arms.gd). Vodka mutes it, like the legs' effects.
func shake_deg() -> float:
	return 0.0 if relieved() else _arm("shakeDeg")

func shake_hz() -> float:
	return float(_cfg["ARMS"]["shakeHz"])

func shake_ease_deg() -> float:
	return float(_cfg["ARMS"]["shakeEaseDeg"])

func throw_range_factor() -> float:
	return _arm("throwRange")

func throw_spread_deg() -> float:
	return _arm("throwSpreadDeg")

# Share of the normal speed on a ladder or pulling up a ledge.
func arm_climb_factor() -> float:
	return _arm("climbSpeed")

func pick_width_factor() -> float:
	return _arm("pickWidth")

# You came down `drop` metres from the top of a jump or fall: hurt legs make you grunt.
func landed(drop: float) -> void:
	if level("legs") == Level.HEALTHY or drop < float(_cfg["LIMP"]["gruntFromM"]):
		return
	grunts += 1
	LimpSound.play(self, "grunt", float(_cfg["LIMP"]["gruntVolume"]))

# The scrape of the bad foot (player.gd, on its footfall).
func drag_step() -> void:
	LimpSound.play(self, "drag", _limp("dragVolume"))

# A landing `drop` metres below the ground you left. Whole metres above the limit cost extra.
func fell(drop: float) -> void:
	var fall: Dictionary = _cfg["FALL"]
	var over := drop - float(fall["fromM"])
	if over < 0.0:
		return
	hurt("legs", float(fall["damage"]) + float(fall["damagePerExtraM"]) * floorf(over))

func hurt(zone: String, amount: float, tell := true) -> void:
	var other := "arms" if zone == "legs" else "legs"
	var first := minf(amount, hp(zone))
	var rest := minf(amount - first, hp(other))
	if first + rest <= 0.0:
		if amount > 0.0:
			_knock_out.call_deferred()  # an old save already at 0 and 0: the next hit still sends you home
		return
	var saved: Dictionary = _state().state["health"]
	saved[zone] = hp(zone) - first
	saved[other] = hp(other) - rest
	var told := zone if first > 0.0 else other
	if hp("legs") <= 0.0:
		saved.erase("splint")  # the fall that finished the legs broke the slats too
	_state().save_game()  # quitting must not heal
	if hp("legs") <= 0.0 and hp("arms") <= 0.0:
		_knock_out.call_deferred()  # after the physics step that hurt you has finished
	elif tell:
		_say(String(_cfg["CAPTION"][told][wound_level(told)]))

# Both zones gone (#765): you come to with a little of each back, and the raid (if you are in one) is over for you.
func _knock_out() -> void:
	if hp("legs") > 0.0 or hp("arms") > 0.0:
		return  # already handled
	var wake: Dictionary = _cfg["KNOCKOUT"]["wake"]
	var saved: Dictionary = _state().state["health"]
	saved.erase("vodka")  # you lie there for hours
	for zone: String in wake:
		saved[zone] = float(wake[zone])
	_state().save_game()
	if _caption != null:
		_caption.visible = false
	var player := get_parent()
	var run := player.get_parent().get_node_or_null("RaidRun")
	if run != null:
		run.knocked_out(player)
		return
	# A fall outside a raid (cellar, yard): home as well, the bag stays as it is.
	Knockout.play(player, [], func(note: String) -> bool:
		var places := player.get_node_or_null("/root/Places")
		if places != null:
			places.pending_note = note
		return false)

# Gives a zone back up to `amount` HP; returns how much it really took.
func heal(zone: String, amount: float) -> float:
	var got := clampf(max_hp(zone) - hp(zone), 0.0, amount)
	if got > 0.0:
		_state().state["health"][zone] = hp(zone) + got
	return got

# ---- medicine from the bag (#771) ----
# data/health.json ITEMS: an entry names its "effect"; each effect is a pair _can_<effect>(item) / _apply_<effect>(item),
# the second returns the line to say. Nothing is taken from the bag until the whole use time has passed standing still.

func is_medicine(id: String) -> bool:
	return (_cfg["ITEMS"] as Dictionary).has(id)

# Starts using a piece from the bag. False when there is nothing it can mend (said on screen, the piece stays).
func start_use(id: String) -> bool:
	if not is_medicine(id) or not (_state().state["bag"] as Array).has(id):
		return false
	cancel_use()
	var item: Dictionary = _cfg["ITEMS"][id]
	if not bool(call("_can_" + String(item["effect"]), item)):
		_say(String(item["nothing"]))
		return false
	using = id
	_use_left = float(item["useSeconds"])
	_use_time = 0.0
	_use_from = (get_parent() as Node3D).global_position
	_show_in_hand(id)
	Sfx.play("pickup", float(GameData.load_data("raidSounds")["RAID_SOUNDS"]["ui"]["pickupVolume"]))  # the rustle of unwrapping
	return true

# H (#787): picks from the bag by data/health.json QUICK and starts it the same way the bag window does.
func quick_heal() -> void:
	var player := get_parent()
	var cuffs: Variant = player.get("cuffs")
	var ledge: Variant = player.get("_ledge")
	if using != "" or not bool(player.get("hands_free")) or bool(player.get("ladder_active")) \
			or (cuffs != null and bool(cuffs.grabbed)) or (ledge != null and bool(ledge.active)):
		return
	var quick: Dictionary = _cfg["QUICK"]
	var worst := _worst_zone()
	var zones := [worst, "arms" if worst == "legs" else "legs"]
	if zones.all(func(z: String) -> bool: return wound_level(z) == Level.HEALTHY):
		_say(String(quick["healthy"]))
		return
	var bag: Array = _state().state["bag"]
	for zone: String in zones:
		for rule: Dictionary in quick["order"]:
			if String(rule.get("zone", zone)) == zone and wound_level(zone) >= int(rule["from"]) and bag.has(rule["item"]):
				start_use(String(rule["item"]))
				return
	_say(String(quick["nothing"]))

func cancel_use() -> void:
	if using == "":
		return
	using = ""
	_show_in_hand("")

func _show_in_hand(id: String) -> void:
	var hands: Variant = get_parent().get("_hands")
	if hands != null and (hands as Node).has_method("hold_medicine"):
		hands.hold_medicine(id)

func _physics_process(delta: float) -> void:
	_drink_tick(delta)
	if using == "":
		return
	var player := get_parent() as Node3D
	var item: Dictionary = _cfg["ITEMS"][using]
	_use_time += delta
	if _use_time < float(item["settleSeconds"]):
		_use_from = player.global_position  # you were still braking when the bag closed
	var cuffs: Variant = player.get("cuffs")
	var caught: bool = cuffs != null and (bool(cuffs.grabbed) or bool(cuffs.cuffed))
	var at := (_state().state["bag"] as Array).find(using)
	if caught or at < 0 or player.global_position.distance_to(_use_from) > float(item["stillM"]):
		cancel_use()
		return
	_use_left -= delta
	if _use_left > 0.0:
		return
	cancel_use()
	_state().bag_remove_at(at)
	_say(String(call("_apply_" + String(item["effect"]), item)))
	_state().save_game()

func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if using != "" and k != null and k.pressed and k.physical_keycode == KEY_ESCAPE:
		cancel_use()
		get_viewport().set_input_as_handled()  # this Esc only stops the bandaging

# The more hurt zone, by the share of its HP left (a tie goes to the legs).
func _worst_zone() -> String:
	return "arms" if hp("arms") / max_hp("arms") < hp("legs") / max_hp("legs") else "legs"

func _can_heal(_item: Dictionary) -> bool:
	return hp(_worst_zone()) < max_hp(_worst_zone())

func _apply_heal(item: Dictionary) -> String:
	var zone := _worst_zone()
	heal(zone, float(item["heal"]))
	return String(item["done"][zone])

func _can_splint(_item: Dictionary) -> bool:
	return wound_level("legs") == Level.BAD  # a splint already on counts as hurt, so no second one

func _apply_splint(item: Dictionary) -> String:
	heal("legs", float(item["heal"]))
	_state().state["health"]["splint"] = true  # in the health dictionary: saved and per player like the HP
	return String(item["done"])

# What a sleep of `minutes` mends (#764): nothing below `long_from` (the bed's long sleep), a set amount for a long one,
# the more hurt zone first, everything for a full night. Returns the line for the wake-up note ("" = nothing to say).
# The bed saves the game afterwards.
func rest(minutes: float, long_from: float) -> String:
	if minutes < long_from:
		return ""
	(_state().state["health"] as Dictionary).erase("splint")  # you take it off for the night
	(_state().state["health"] as Dictionary).erase("vodka")  # and sleep the vodka off (#786)
	var sleep: Dictionary = _cfg["SLEEP"]
	var zones: Array = _cfg["ZONES"].keys()
	zones.sort_custom(func(a: String, b: String) -> bool: return hp(a) / max_hp(a) < hp(b) / max_hp(b))
	var budget := float(sleep["longHeals"])
	if minutes >= float(sleep["fullNightMinutes"]):
		budget = max_hp("legs") + max_hp("arms")
	var mended: Array[String] = []
	var fine := true
	for zone: String in zones:
		var got := heal(zone, budget)
		budget -= got
		if got > 0.0:
			mended.append(zone)
			fine = fine and hp(zone) >= max_hp(zone)
	if mended.is_empty():
		return ""
	var who: String = "both" if mended.size() > 1 else mended[0]
	return String(sleep["fine" if fine else "better"][who])

func _say(text: String) -> void:
	if _caption == null:
		_caption = Caption.new()
		add_child(_caption)
		_caption.setup(_cfg["CAPTION"])
	_caption.write("", "", text)
	_caption.visible = true
	_caption_left = float(_cfg["CAPTION"]["seconds"])

func _process(delta: float) -> void:
	if _caption_left > 0.0:
		_caption_left -= delta
		if _caption_left <= 0.0:
			_caption.visible = false
	var low := very_low()
	if low and _breath == null:
		_breath = LimpSound.loop(self, float(_cfg["LIMP"]["breathVolume"]))
	elif not low and _breath != null:
		_breath.queue_free()
		_breath = null

# ---- the feldsher (#788, phone_calls.gd) ----

func missing_hp() -> float:
	return max_hp("legs") - hp("legs") + max_hp("arms") - hp("arms")

# Both zones full, the splint off, the vodka out of you. The caller saves.
func heal_all() -> void:
	for zone: String in _cfg["ZONES"]:
		heal(zone, max_hp(zone))
	_clear_ailments()

# By name (data/health.json FELDSHER.clears), so whoever adds a state (#786) lists its key there.
func _clear_ailments() -> void:
	var saved: Dictionary = _state().state["health"]
	saved.erase("splint")
	for key: String in _cfg["FELDSHER"]["clears"]:
		saved.erase(key)

# A burn from a live wire (#847, fuse_box.gd): the same damage as any hurt, but the line says what happened.
func burn(zone: String, amount: float, words: String) -> void:
	hurt(zone, amount)
	if hp("legs") > 0.0 or hp("arms") > 0.0:
		_say(words)
