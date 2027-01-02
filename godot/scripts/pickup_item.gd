# An item lying on the floor: look at it, press E, it goes into the bag (GameState.bag_add).
# Placeholder low-poly shape in the item's ICONS skin colour (data/inventory.json); a too heavy item stays.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const Sfx := preload("res://scripts/sfx.gd")
const BottleScript := preload("res://scripts/thrown_bottle.gd")
const SausageScript := preload("res://scripts/thrown_sausage.gd")
const SackItems := preload("res://scripts/bag_sack_items.gd")
const ManholeArt := preload("res://scripts/manhole_art.gd")
const ScrapCart := preload("res://scripts/scrap_cart.gd")
const ThickCable := preload("res://scripts/thick_cable.gd")
const ScrapUnscrew := preload("res://scripts/scrap_unscrew.gd")

var item_id := ""
var spot_id := ""
var place_id := ""
var dropped := false  # thrown out of the bag by the player (kept in GameState "dropped", not "picked")
var net_loot: Node = null  # tests only: a NetLoot to use instead of the Net autoload's (net_loot.gd shared())

func _ready() -> void:
	var name_pl := String(GameData.load_data("items")["ITEMS"][item_id]["name"])
	var icon := (GameData.load_data("inventory")["ICONS"] as Dictionary).get(item_id, {}) as Dictionary
	var col := Color(String(icon.get("skin", "#cdb98a")))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 1.0
	var mesh := MeshInstance3D.new()
	var half_h := 0.05
	match String(icon.get("shape", "disc")):
		"coil":  # a flat ring of cord
			var t := TorusMesh.new()
			t.inner_radius = 0.1
			t.outer_radius = 0.22
			t.rings = 10
			t.ring_segments = 6
			mesh.mesh = t
			half_h = 0.06
		"bundle":  # a short thick roll of cable lying on its side
			var c := CylinderMesh.new()
			c.top_radius = 0.1
			c.bottom_radius = 0.1
			c.height = 0.4
			c.radial_segments = 8
			mesh.mesh = c
			mesh.rotation.z = PI * 0.5
			half_h = 0.1
		"roll":  # the bag's gauze roll, on its side (#771, #966), greyed by the skin colour so the torch does not blow it out
			mesh.mesh = SackItems.mesh_of(item_id)
			var tinted: StandardMaterial3D = SackItems.material().duplicate()
			tinted.albedo_color = col
			mat = tinted
			mesh.rotation.y = deg_to_rad(50.0)  # side on, a bit of the wound end showing: end-on it reads as a disc
			half_h = 0.0
		"pack", "splint", "flask", "tin", "catcon", "rock":  # the same model as in the bag (#784, #785, #786); it lies on its own base
			mesh.mesh = SackItems.mesh_of(item_id)
			mat = SackItems.material()
			half_h = 0.0
		"lid":  # the manhole lid (#1128), the same mesh as the one in the street, flat on the floor
			mesh.mesh = ManholeArt.lid_mesh()
			mat = ManholeArt.material()
			half_h = 0.0
		"bottle":  # lying on its side (#755)
			mesh.mesh = BottleScript.build_mesh()
			mat = SackItems.material()
			mesh.rotation.z = PI * 0.5
			half_h = 0.036
		"rod":  # a sausage lying on its bend: the same model as the thrown one (#890)
			mesh.mesh = SausageScript.build_mesh()
			mat = SausageScript.material()
			half_h = float(Throwing.spec("sausage")["radius"])
		_:  # medal: a small disc
			var d := CylinderMesh.new()
			d.top_radius = 0.07
			d.bottom_radius = 0.07
			d.height = 0.02
			d.radial_segments = 10
			mesh.mesh = d
			half_h = 0.01
	if item_id.begins_with("power_cable"):  # thick black cable (#1050): the bag's coil with its bright cut ends; a black roll was lost in the dark
		mesh.mesh = SackItems.mesh_of(item_id)
		mat = SackItems.material()
		mesh.rotation = Vector3.ZERO
		half_h = 0.0
	mesh.material_override = mat
	mesh.position.y = half_h
	add_child(mesh)
	var it := InteractableScript.new()
	it.prompt_text = "Podnieś: " + name_pl
	it.hold_seconds = 0.0
	it.add_box(Vector3(0.6, 0.4, 0.6), Vector3(0, 0.15, 0))
	add_child(it)
	it.used.connect(_on_used)
	ThickCable.watch(it, item_id, dropped)  # no grinder: says so instead (#1211)
	ScrapUnscrew.watch(it, item_id, dropped)  # a radiator or a rim in its place: E is held (#1287)
	var loot := NetLoot.shared(self)
	if loot != null:
		loot.register(self)
	if not dropped:
		get_tree().call_group("scrap_watch", "scrap_back", NetLoot.key_of(place_id, spot_id))   # put back (net_loot.gd)

# The depot's guards may miss it later (#1131); what a player threw down was never its place.
func _tell_watch() -> void:
	if not dropped:
		get_tree().call_group("scrap_watch", "scrap_taken", NetLoot.key_of(place_id, spot_id), global_position + Vector3(0.0, 0.15, 0.0),
				float(GameData.load_data("items")["ITEMS"][item_id]["weightKg"]))

func _on_used() -> void:
	if ThickCable.blocks(self, item_id, dropped):  # before ask(): the host is not bothered
		ThickCable.refuse(self)
		return
	var loot := NetLoot.shared(self)  # in a joint raid the host decides who gets it (net_loot.gd)
	if loot != null and loot.ask(self):
		return
	net_take()

# The pickup itself: into the bag, off the floor. Offline directly; in a joint raid when the host said "yours".
# Returns false when the bag refused it (net_loot.gd then gives the piece back to the room).
func net_take() -> bool:
	var ui := (GameData.load_data("raidSounds")["RAID_SOUNDS"] as Dictionary)["ui"] as Dictionary
	# Too heavy for the bag and the cart is at hand: it goes onto the cart (#850).
	var gs := get_node("/root/GameState")
	var cart := ScrapCart.reachable(self)
	var on_cart: bool = cart != null and not gs.bag_fits(item_id) and cart.add_item(item_id)
	if on_cart:
		cart.tell_loaded(item_id)
	if on_cart or gs.bag_add(item_id):
		# Heavier piece = louder (as actionSounds.js playPickup): 1 kg or less = pickupVolume, 10 kg or more = pickupVolumeHeavy.
		var kg := float(GameData.load_data("items")["ITEMS"][item_id]["weightKg"])
		var k := clampf((kg - 1.0) / 9.0, 0.0, 1.0)
		Sfx.play("pickup", lerpf(float(ui["pickupVolume"]), float(ui["pickupVolumeHeavy"]), k))
		if dropped:
			get_node("/root/GameState").remove_dropped(place_id, spot_id)
		else:
			get_node("/root/GameState").mark_picked(place_id, spot_id)
		_tell_watch()
		ThickCable.cut(self, item_id, dropped)
		queue_free()
		return true
	Sfx.play("bagFull", float(ui["bagFullVolume"]))  # the bag is full: a dull thud
	return false

# A friend (or somebody faster) took it: it is gone from the floor and from my save's list, with no sound or bag change.
func net_gone() -> void:
	var gs := get_node("/root/GameState")
	if dropped:
		gs.remove_dropped(place_id, spot_id)
	else:
		gs.mark_picked(place_id, spot_id)
	_tell_watch()
	queue_free()
