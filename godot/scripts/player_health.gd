# Your legs and arms (#762, first stage of #155): a child of the Player named "Health" (player.gd).
# Each zone has its own HP in GameState.state["health"] (a missing zone is full, so a new game heals everything).
# Saved, and each player keeps their own in a room (net_state.gd). Damage beyond what a zone has left goes to the other one.
# No numbers on screen: one short caption at the moment of injury, the rest is felt in how you move.
# Numbers: data/health.json. Test: test/fall_health_test.gd.
extends Node

const GameData := preload("res://scripts/game_data.gd")
const Caption := preload("res://scripts/world_caption.gd")
const LimpSound := preload("res://scripts/limp_sound.gd")
const Knockout := preload("res://scripts/knockout.gd")

enum Level { HEALTHY, HURT, BAD }

var _cfg: Dictionary
var _caption: Caption
var _caption_left := 0.0
var _breath: AudioStreamPlayer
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

func level(zone: String) -> Level:
	var share := hp(zone) / max_hp(zone)
	if share <= float(_cfg["STATE"]["badAt"]):
		return Level.BAD
	return Level.HURT if share < float(_cfg["STATE"]["hurtBelow"]) else Level.HEALTHY

# What hurt legs leave of your speed (walking, running, crouching, sliding).
func speed_factor() -> float:
	return 1.0 - float(_cfg["LEGS"]["slowPerLevel"]) * level("legs")

# Bad legs cannot throw themselves into a slide at all.
func can_slide() -> bool:
	return level("legs") < int(_cfg["LEGS"]["noSlideFromLevel"])

# The rest of a limp (#763, data/health.json LIMP: one value per leg level).
func _limp(key: String) -> float:
	return float((_cfg["LIMP"][key] as Array)[level("legs")])

# How much louder your footfalls are to a guard (player_stealth.gd).
func noise_factor() -> float:
	return _limp("noise")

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

func hurt(zone: String, amount: float) -> void:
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
	_state().save_game()  # quitting must not heal
	if hp("legs") <= 0.0 and hp("arms") <= 0.0:
		_knock_out.call_deferred()  # after the physics step that hurt you has finished
	else:
		_say(String(_cfg["CAPTION"][told][level(told)]))

# Both zones gone (#765): you come to with a little of each back, and the raid (if you are in one) is over for you.
func _knock_out() -> void:
	if hp("legs") > 0.0 or hp("arms") > 0.0:
		return  # already handled
	var wake: Dictionary = _cfg["KNOCKOUT"]["wake"]
	var saved: Dictionary = _state().state["health"]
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

# What a sleep of `minutes` mends (#764): nothing below `long_from` (the bed's long sleep), a set amount for a long one,
# the more hurt zone first, everything for a full night. Returns the line for the wake-up note ("" = nothing to say).
# The bed saves the game afterwards.
func rest(minutes: float, long_from: float) -> String:
	if minutes < long_from:
		return ""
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
