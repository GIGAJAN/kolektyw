# A radiator or a wheel rim lying in its place is bolted on (#1287): hold E to unscrew it, long and loud with bare hands, quick and
# quiet with the wrench. What a player threw down is loose and is taken at once. Numbers: data/scrap.json, only the `hands` and
# `wrench` columns of EXTRACT_SECONDS / EXTRACT_NOISE / EXTRACT_SOUND (rods, beams, crowbar and grinder are unused on purpose);
# Godot's own words, sounds and noise tail are under UNSCREW. A child of one piece's Interactable, like thick_cable.gd: the
# tools can arrive mid-raid.
extends Node

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Snd := preload("res://scripts/catalytic_sound.gd")
const ScrapCart := preload("res://scripts/scrap_cart.gd")

var _it: Interactable
var _item := ""
var _name := ""
var _sound: AudioStreamPlayer3D

static func watch(it: Interactable, item_id: String, dropped: bool) -> void:
	var cfg: Dictionary = GameData.load_data("scrap")
	if dropped or not (cfg["UNSCREW"]["items"] as Array).has(item_id):
		return
	var w: Node = (load("res://scripts/scrap_unscrew.gd") as GDScript).new()
	w._it = it
	w._item = item_id
	w._name = String(GameData.load_data("items")["ITEMS"][item_id]["name"])
	it.add_child(w)
	w._process(0.0)

func _tool() -> String:
	return "wrench" if (get_node("/root/GameState").state["tools"] as Array).has("wrench") else "hands"

# Neither the bag nor a cart at hand takes it: said at once, before any loud work (the same question as net_loot.gd ask()).
func _no_room() -> bool:
	if get_node("/root/GameState").bag_fits(_item):
		return false
	var cart := ScrapCart.reachable(_it)
	return cart == null or not cart.has_room(_item)

func _process(_delta: float) -> void:
	var cfg: Dictionary = GameData.load_data("scrap")
	if _no_room():
		_it.prompt_text = String(cfg["UNSCREW"]["prompts"]["noRoom"]) % _name
		_it.hold_seconds = 0.0  # no ring: one press and pickup_item.gd refuses it with the usual thud
		return
	var how := _tool()
	_it.prompt_text = String(cfg["UNSCREW"]["prompts"][how]) % _name
	_it.hold_seconds = float(cfg["EXTRACT_SECONDS"][_item][how])

# Heard only while the hold is really running (as manhole.gd): looked at, E down and the ring filling.
func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player")
	var interactor: Node = null if player == null else player.get_node_or_null("Interactor")
	if interactor == null or not (_it.is_aimed and Input.is_action_pressed("interact") and float(interactor.get("progress")) > 0.0) or _no_room():
		_quiet()
		return
	var cfg: Dictionary = GameData.load_data("scrap")
	var how := _tool()
	player.stealth.bump_noise(float(cfg["EXTRACT_NOISE"][how]["level"]), float(cfg["UNSCREW"]["noiseHoldS"]))
	if _sound != null and String(_sound.get_meta(&"how")) != how:
		_quiet()  # the wrench arrived while pulling
	if _sound == null:
		var s: Dictionary = cfg["UNSCREW"]["sound"][how]
		_sound = Snd.player(_it, String(s["stream"]), float(cfg["EXTRACT_SOUND"][how]["volume"]))
		_sound.pitch_scale = float(s["pitch"])
		_sound.set_meta(&"how", how)
		_sound.finished.connect(_sound.play)  # the ratchet's clicks carry no loop marks
		if Sfx.available():
			_sound.play()

func _quiet() -> void:
	if _sound != null:
		_sound.queue_free()
		_sound = null
