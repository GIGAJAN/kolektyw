# Thick cable can only be cut with the angle grinder (#1211), as the kiosk says. The rule is the JS one
# (src/raid/tools.js needsGrinder), the words, the refusal and the loud cut. Used by pickup_item.gd and cable_run.gd.
# As a node: a child of one thick piece, so its prompt follows the tools (in a room they can arrive mid-raid).
extends Node

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Snd := preload("res://scripts/catalytic_sound.gd")
const Acoustics := preload("res://scripts/acoustics.gd")

const PROMPT := "%s:\npotrzebna szlifierka kątowa"  # two lines: one does not fit a 4:3 screen
const NOTE := "Za gruby na ręczne cięcie. Potrzebna szlifierka kątowa."
const NOTE_S := 2.5

var _it: Interactable
var _prompt := ""       # what the piece says once it can be cut
var _hold := 0.0
var _blocked_prompt := ""

static func is_thick(item_id: String) -> bool:
	var rules: Dictionary = GameData.load_data("tools")["TOOL_RULES"]
	var item: Dictionary = GameData.load_data("items")["ITEMS"][item_id]
	# the motors are kind "cable" in the data too, but nobody saws a motor
	return String(item.get("kind", "")) == "cable" and float(item["weightKg"]) >= float(rules["thickCableKg"]) \
			and not (rules["notCable"] as Array).has(item_id)

# What a player threw down was cut already.
static func blocks(from: Node, item_id: String, dropped: bool) -> bool:
	return not dropped and is_thick(item_id) \
			and not (from.get_node("/root/GameState").state["tools"] as Array).has("angle_grinder")

static func watch(it: Interactable, item_id: String, dropped: bool) -> void:
	if dropped or not is_thick(item_id):
		return
	var w: Node = (load("res://scripts/thick_cable.gd") as GDScript).new()
	w._it = it
	w._prompt = it.prompt_text
	w._hold = it.hold_seconds
	w._blocked_prompt = PROMPT % String(GameData.load_data("items")["ITEMS"][item_id]["name"])
	it.add_child(w)
	w._process(0.0)

func _process(_delta: float) -> void:
	var no := blocks(self, "lead_sheathed_cable", false)  # any thick one: the answer is the same
	_it.prompt_text = _blocked_prompt if no else _prompt
	_it.hold_seconds = 0.0 if no else _hold  # no ring to fill for something you cannot do

static func refuse(from: Node) -> void:
	from.get_node("/root/Places").show_note(NOTE, NOTE_S)
	var ui: Dictionary = GameData.load_data("raidSounds")["RAID_SOUNDS"]["ui"]
	Sfx.play("bagFull", float(ui["bagFullVolume"]))

# The piece went into the bag or onto the cart: the grinder whines and it is heard. Call before the piece is freed.
static func cut(piece: Node3D, item_id: String, dropped: bool, height := 0.0) -> void:
	if dropped or not is_thick(item_id):
		return
	var cfg: Dictionary = GameData.load_data("tools")["TOOL_RULES"]["thickCableNoise"]
	var tree := piece.get_tree()
	var player := tree.get_first_node_in_group("player")
	if player != null and player.get("stealth") != null:
		player.stealth.bump_noise(float(cfg["level"]), float(cfg["holdS"]))
	# On the root: the piece frees itself, and the list of loot it hangs in may hold nothing but loot.
	var snd := AudioStreamPlayer3D.new()
	snd.bus = Acoustics.world_bus()
	snd.stream = Snd.stream("whine")
	snd.volume_db = Sfx.db(float(cfg["volume"]))
	snd.unit_size = 4.0
	snd.add_to_group("grinder_cut")
	tree.root.add_child(snd)
	snd.global_position = piece.global_position + Vector3(0.0, height, 0.0)
	if Sfx.available():
		snd.play()
	var done := tree.create_timer(float(cfg["holdS"]))  # the whine loops: stop it
	done.timeout.connect(snd.stop)
	done.timeout.connect(snd.queue_free)
