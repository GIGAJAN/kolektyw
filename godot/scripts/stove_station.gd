# The barrel stove in the cellar (port of src/cellar/stoveStation.js): look at it, press E, all cables in the stash burn.
# No bar on the screen (#682): the stove itself shows how far the work is (stove_fire.gd), then a message says what you got.
# The pure logic lives in cellar_processing.gd. Leaving the cellar mid-burn finishes the burn at once (_exit_tree).
# Baked into the place by tools/bake_place.gd (place_setup.json "cellar" -> "stove").
extends Node3D

const Proc := preload("res://scripts/cellar_processing.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const WorkHudScript := preload("res://scripts/work_hud.gd")
const StoveFire := preload("res://scripts/stove_fire.gd")
const Sfx := preload("res://scripts/sfx.gd")
const LevelLook := preload("res://scripts/station_upgrades.gd")
const GameData := preload("res://scripts/game_data.gd")

# Where the interaction box sits (the stove is baked in the cellar .glb, JS: x = -3.2, z = 1.6, hatch faces +x).
@export var box_centre := Vector3(-3.0, 0.6, 1.6)
@export var box_size := Vector3(0.9, 1.2, 0.9)
@export var light_position := Vector3(-2.55, 0.55, 1.6)
@export var max_distance := 2.4

var burning := false
var burn_left := 0.0
var burn_total := 1.0
var last_result: Dictionary = {}  # what the last burn gave (for the test)
var _gs: Node
var _hud: CanvasLayer
var fire: StoveFire  # what the player sees: charge, flames, hot steel, the light from the door
var _roar := 0.0
var _it: Interactable
var _roar_sound: AudioStreamPlayer3D  # the fire roar loop; lives while burning and fading out
var _snd: Dictionary  # CELLAR_SOUNDS.stove / .hatch (data/cellarSounds.json)

func _ready() -> void:
	_gs = get_node("/root/GameState")
	var cs := GameData.load_data("cellarSounds")["CELLAR_SOUNDS"] as Dictionary
	_snd = {"stove": cs["stove"], "hatch": cs["hatch"]}
	_hud = WorkHudScript.new()
	add_child(_hud)
	var look := GameData.load_data("stove_fire")
	var off := look["from_light"] as Array
	fire = StoveFire.new()
	fire.position = light_position + Vector3(off[0], off[1], off[2])  # the floor under the drum: moves with the stove
	add_child(fire)
	fire.setup(look)
	LevelLook.watch(self, "stove", fire.set_level_look)
	_it = InteractableScript.new()
	_it.prompt_text = "Spal kable w piecu"
	_it.max_distance = max_distance
	_it.position = box_centre
	_it.add_box(box_size)
	add_child(_it)
	_it.used.connect(_on_used)

func _on_used() -> void:
	if burning:
		return
	if not Proc.has_cables(_gs):
		var text := "Nie masz kabli do spalenia. Przywieź je z wyprawy."
		if Proc.bag_has_cables(_gs):
			text += " Najpierw rozpakuj torbę do szafy."
		_hud.message(text, Palette.TEXT_PAPER)
		return
	burn_total = float(Proc.stove_effects(_gs)["burnSeconds"])
	burn_left = burn_total
	burning = true
	_it.enabled = false  # no words over the stove while it works
	fire.start(_main_metal())
	# The lid clanks, then the roar fades in (as cellarAudio.js).
	var hatch := _snd["hatch"] as Dictionary
	Sfx.play_at(fire.light, "hatch", float(hatch["volume"]), float(hatch["refDistance"]))
	if _roar_sound == null:
		_roar_sound = Sfx.loop_at(fire.light, "stoveRoar", 0.0, float((_snd["stove"] as Dictionary)["refDistance"]))

func _process(delta: float) -> void:
	_roar += ((1.0 if burning else 0.0) - _roar) * minf(1.0, delta * 4.0)
	if _roar_sound != null:
		_roar_sound.volume_db = Sfx.db(float((_snd["stove"] as Dictionary)["roarVolume"]) * _roar)
		if not burning and _roar < 0.01:  # faded out: stop the loop
			Sfx.stop_loop(_roar_sound)
			_roar_sound = null
	if not burning:
		return
	burn_left -= delta
	fire.set_work(1.0 - burn_left / burn_total)
	if burn_left <= 0.0:
		_finish()

func _finish() -> void:
	burning = false
	burn_left = 0.0
	fire.finish()
	_it.enabled = true
	var result := Proc.burn_all_cables(_gs)
	var heat := Proc.add_smoke(_gs, float(result["plasticKg"]))
	last_result = result
	var n := int(result["pieces"])
	_hud.message("Spalono %d %s → %s · dym: +%d Heat" % [n, Proc.pieces_word(n), Proc.metals_text(result["metals"]), heat], Palette.FIRE)
	_gs.save_game()

# The bare wire left in the fire has the colour of the metal there is most of.
func _main_metal() -> Color:
	var kg := {"copper": 0.0, "aluminium": 0.0, "lead": 0.0}
	var items := GameData.load_data("items")["ITEMS"] as Dictionary
	for e: Dictionary in _gs.state["inventory"]:
		if Proc.is_cable(String(e["item"])):
			var inside := items[e["item"]].get("contains", {}) as Dictionary
			for m: String in kg:
				kg[m] += float(inside.get(m, 0.0)) * int(e["count"])
	if kg["copper"] >= maxf(kg["aluminium"], kg["lead"]):
		return Palette.COPPER
	return Palette.ALUMINIUM if kg["aluminium"] >= kg["lead"] else Palette.LEAD_GREY

# Leaving the cellar mid-burn: finish the job at once, so nothing is lost.
func _exit_tree() -> void:
	Sfx.stop_loop(_roar_sound)
	_roar_sound = null
	if burning and _gs != null:
		burning = false
		var result := Proc.burn_all_cables(_gs)
		Proc.add_smoke(_gs, float(result["plasticKg"]))
		_gs.save_game()
