# The player's side of stealth: a child of the Player that measures the light on you and how you move, and keeps three numbers
# (0..1; the pushed scrap cart alone may take noise past 1) up to date for everyone who reads them later (the eye HUD now, the guards' brain on the host later):
#   visibility - how well you stand out (StealthSense.visibility), noise - how loud you are (StealthSense.noise),
#   light - the light on your spot before posture (StealthSense.light_level).
# The maths is all in stealth_sense.gd (pure functions); this node only gathers the inputs from the world:
#  - your posture and speed: Player.stealth_state() (player.gd),
#  - the lamps near you: every OmniLight3D / SpotLight3D of the place, found once and kept (new ones are caught as they appear);
#    a lamp counts only if you are inside its range (and its cone) and nothing solid is between it and you; your own torch and
#    hands are skipped (your torch gives you away instead). A torch lying on the ground is a lamp like any other.
#  - the moonlight through the roof and windows of the depot 6 halls (#582, MoonPatches.at: a baked map, no rays): the brightest of
#    your chest, your head and four points a body's radius around the chest, so a thin glazing bar does not hide a whole man.
#    Feet and shins in the light (same spread, LIGHT.footHeights) count at LIGHT.moonFeet, for the pale floor you stand on,
#    It goes into the same light sum as the lamps (the `moon` extra), eased over LIGHT.moonSmooth seconds of game time,
#  - the floor under you: a collider (or its parent) may carry the meta "surface" ("metal", "grass" ...; a SURFACES key of
#    stealth.json). Nothing tagged = concrete. Places can tag floors later; nothing here has to change.
# Numbers measured on the world are refreshed every LIGHT.updateEvery seconds (like the JS game), the rest every frame.
extends Node

const GameData := preload("res://scripts/game_data.gd")
const Sense := preload("res://scripts/stealth_sense.gd")

var visibility := 0.0     # 0..1
var noise := 0.0          # 0..1
var light := 0.0          # 0..1: the light on your spot (your own torch counted)
var ambient := 0.0        # 0..1: the same without your own torch
var beam := 0.0           # 0..1: how bright a light is on you (the eye's pupil shrinks); not a guard's beam yet
var stance := "stand"     # "stand" / "crouch"
var prone := false        # lying (#1243): stance stays "crouch" for those who ask (guards, dog, eye, the net); your noise and visibility use "prone"
var move := "still"       # "still" / "walk" / "run" / "slide" / "ladder" / "ledge" (what the noise is based on)
var surface := "concrete"
var torch_on := false
var cover := 1.0          # share of your visibility left while something hides you (under a car, #862)
var lamps_near := 0       # how many lamps lit you at the last measurement (tests, debugging)
var moon := 0.0           # 0..1: the moonlight from roof and windows counted on you, eased (moonlight_on)

var _player: CharacterBody3D
var _lights: Array = []       # OmniLight3D / SpotLight3D of the place
var _lamps: Array = []        # last measurement: [{distance, range, energy}]
var _moon_now := 0.0          # last measurement of the moonlight, what `moon` eases towards
var _moon_drawn: Node         # the place's moon patches; null = no such thing here (the map's coordinates mean nothing elsewhere)
var _every := 0.15
var _timer := 0.0
var _land_left := 0.0
var _bump := 0.0
var _bump_left := 0.0
var _cart := 0.0
var _cart_left := 0.0

func _ready() -> void:
	_player = get_parent() as CharacterBody3D
	_every = float(GameData.load_data("stealth")["LIGHT"]["updateEvery"])
	get_tree().node_added.connect(_on_node_added)
	call_deferred("_scan_lights")  # the place's lights may be built after the player

func _scan_lights() -> void:
	for n in get_tree().root.find_children("*", "Light3D", true, false):
		_add_light(n)
	if _moon_drawn == null:
		_moon_drawn = get_tree().root.find_child(MoonPatches.NAME, true, false)

func _on_node_added(n: Node) -> void:
	if n.name == MoonPatches.NAME:
		_moon_drawn = n
	if n is Light3D:
		_add_light(n)

func _add_light(n: Node) -> void:
	if not (n is OmniLight3D or n is SpotLight3D) or _lights.has(n):
		return
	if _player != null and _player.is_ancestor_of(n):
		return  # your own torch and the light on your hands
	_lights.append(n)

## A heavy landing: loud for NOISE.landFor seconds (player.gd calls this).
func report_landing() -> void:
	_land_left = float(GameData.load_data("stealth")["NOISE"]["landFor"])

## The pushed scrap cart (#851), told every tick. It is iron, not your body, so it may pass a sprint's 1.0: ears carry
## farther, the bar and the eye just stay full. Gone `hold` seconds after the last call.
func report_cart(level: float, hold: float) -> void:
	_cart = level
	_cart_left = hold

## Any one-off noise (a pickup, a torn cable): level 0..1 rings for `hold` seconds.
func bump_noise(level: float, hold: float) -> void:
	_bump = maxf(_bump, level)
	_bump_left = maxf(_bump_left, hold)

func _process(delta: float) -> void:
	if _player == null or not _player.has_method("stealth_state"):
		return
	var st: Dictionary = _player.stealth_state()
	_land_left = maxf(0.0, _land_left - delta)
	_bump_left = maxf(0.0, _bump_left - delta)
	if _bump_left <= 0.0:
		_bump = 0.0
	_cart_left = maxf(0.0, _cart_left - delta)
	if _cart_left <= 0.0:
		_cart = 0.0
	_timer -= delta
	if _timer <= 0.0:
		_timer = _every
		_measure(st)
	moon = move_toward(moon, _moon_now, delta / float(GameData.load_data("stealth")["LIGHT"]["moonSmooth"]))
	_update(st)

# The cheap part, every frame: posture, speed, noise and visibility from the last light measurement.
func _update(st: Dictionary) -> void:
	var speed_frac := float(st["speed"]) / maxf(0.01, float(st["run_speed"]))
	torch_on = bool(st["torch"])
	stance = "crouch" if bool(st["crouched"]) else "stand"
	prone = bool(st.get("prone", false))
	var pose := "prone" if prone else stance
	if bool(st["ledge"]):
		move = "ledge"
	elif bool(st["climbing"]):
		move = "ladder" if bool(st["climb_moving"]) else "still"
		speed_frac = 0.4 if bool(st["climb_moving"]) else 0.0
	elif bool(st["slide"]):
		move = "slide"
	elif not bool(st["on_floor"]):
		move = "still"  # in the air no foot touches the floor; the landing is the noise
	else:
		move = Sense.move_kind(speed_frac)
	# Hurt legs (#763) make what your feet do louder (steps, a landing), not your breath or what your hands drop or tear.
	var feet := Sense.noise(pose, move, surface, {"landing": _land_left > 0.0, "pace": _pace(float(st["speed"]))})
	if move != "ladder" and move != "ledge":
		feet *= float(st.get("limp", 1.0))
	var rest := Sense.noise(pose, "still", surface, {"panting": float(st["panting"]), "bump": _bump})
	noise = maxf(clampf(maxf(feet, rest), 0.0, 1.0), _cart)
	var l_cfg: Dictionary = GameData.load_data("stealth")["LIGHT"]
	var sky := {"moon": moon * float(l_cfg["moonPatch"])}
	ambient = Sense.light_level(false, _lamps, sky)
	beam = clampf(ambient / float(l_cfg["beam"]), 0.0, 1.0)
	light = Sense.light_level(torch_on, _lamps, sky)
	visibility = Sense.visibility(light, pose, speed_frac, {"torch_on": torch_on}) * cover

# How fast you really go, as a share of the full pace of what you are doing on the legs you have (#931): pushing the cart or
# starting to walk is below it. Hurt legs (or a dog holding you) lower the full pace too, so a limp stays as loud as #763 made it.
func _pace(speed: float) -> float:
	var p: Dictionary = GameData.load_data("player")["PLAYER"]
	var full := float(p["crouchSpeed"] if stance == "crouch" else (p["runSpeed"] if move == "run" else p["walkSpeed"]))
	if prone:
		full = float(p["proneSpeed"])
	var health: Node = _player.get("health")
	if health != null:
		full *= float(health.call("speed_factor"))
	return speed / maxf(0.01, full)

# The part that asks the world: lamps with a clear line to you, and the floor.
func _measure(st: Dictionary) -> void:
	var sense_cfg: Dictionary = GameData.load_data("stealth")["SENSE"]
	var chest := _player.global_position + Vector3.UP * float(sense_cfg["crouchHeight"] if bool(st["crouched"]) else sense_cfg["standHeight"])
	var space := _player.get_world_3d().direct_space_state
	_lamps.clear()
	var i := _lights.size() - 1
	while i >= 0:  # (walking backwards: lights that were freed are dropped on the way)
		var l = _lights[i]
		if not is_instance_valid(l):
			_lights.remove_at(i)
		else:
			var lamp := _lamp_data(l as Light3D, chest, space)
			if not lamp.is_empty():
				_lamps.append(lamp)
		i -= 1
	lamps_near = _lamps.size()
	_moon_now = _moonlight(chest.y - _player.global_position.y)
	surface = _surface_under()

func _moonlight(chest_height: float) -> float:
	if not is_instance_valid(_moon_drawn) or not _moon_drawn.is_inside_tree():
		return 0.0
	var feet := _player.global_position
	var head: Vector3 = _player.call("head_world_position") if _player.has_method("head_world_position") else feet + Vector3.UP * chest_height
	return moonlight_on(feet, chest_height, head)

## 0..1: the moonlight that counts on a man standing at `feet`: the brightest point of his body, or moonFeet x the brightest
## point of his feet and shins, whichever is more. Every height is taken in the middle and a body's radius to four sides.
static func moonlight_on(feet: Vector3, chest_height: float, head: Vector3) -> float:
	var l: Dictionary = GameData.load_data("stealth")["LIGHT"]
	var r := float(GameData.load_data("player")["PLAYER"]["radius"])
	var body := MoonPatches.at(head)
	var legs := 0.0
	for side: Vector3 in [Vector3.ZERO, Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
		body = maxf(body, MoonPatches.at(feet + side + Vector3.UP * chest_height))
		for h: float in l["footHeights"]:
			legs = maxf(legs, MoonPatches.at(feet + side + Vector3.UP * h))
	return maxf(body, float(l["moonFeet"]) * legs)

# {distance, range, energy} of one light if it reaches you, else {}.
func _lamp_data(l: Light3D, chest: Vector3, space: PhysicsDirectSpaceState3D) -> Dictionary:
	if not l.is_visible_in_tree() or l.light_energy <= 0.0 or l.light_negative or (l.light_cull_mask & 1) == 0:
		return {}
	var from := l.global_position
	var reach := 0.0
	if l is OmniLight3D:
		reach = (l as OmniLight3D).omni_range
	else:
		var spot := l as SpotLight3D
		reach = spot.spot_range
		var axis := -spot.global_transform.basis.z.normalized()
		var to_you := (chest - from).normalized()
		if rad_to_deg(axis.angle_to(to_you)) > spot.spot_angle:
			return {}  # outside the cone (a torch lying with its back to you does not light you)
	var d := from.distance_to(chest)
	if d >= reach:
		return {}
	var q := PhysicsRayQueryParameters3D.create(from, chest, 1, [_player.get_rid()])
	if not space.intersect_ray(q).is_empty():
		return {}  # a wall or a crate is in the way: no light
	return {"distance": d, "range": reach, "energy": l.light_energy}

# The floor under your feet: meta "surface" on the collider or one of its parents (three levels), else concrete.
func _surface_under() -> String:
	var all: Dictionary = GameData.load_data("stealth")["SURFACES"]
	var q := PhysicsRayQueryParameters3D.create(_player.global_position + Vector3.UP * 0.2, _player.global_position + Vector3.DOWN * 0.6, 1, [_player.get_rid()])
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(q)
	var n: Node = hit.get("collider") as Node if not hit.is_empty() else null
	for _k in 4:
		if n == null:
			break
		if n.has_meta("surface") and all.has(String(n.get_meta("surface"))):
			return String(n.get_meta("surface"))
		n = n.get_parent()
	return "concrete"
