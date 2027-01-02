# The ground a few steps ahead (#1216, a look sample, numbers: data/night.json "ground"). With the gaze level the torch's round beam
# passes over the ground, which stayed black. So a warm pool without a shadow lies down there, full with the torch level and gone
# when you look down at your feet (the beam itself is there) or up. Tilting the beam alone was tried: it took a third of the light
# off every wall in front of you and the ground still stayed under 7 of 255.
# The light hangs about 4 m AHEAD of the torch and points straight down, with a negative fade (stronger away from the light, nothing
# right beside it): a wall farther off gets it only grazingly. Shining from the hand it bleached pale walls.
# Without a shadow it would also lie behind whatever you stand in front of (beside a door jamb: like a second torch). So five sight
# lines ask whether the middle of the beam gets there. The answer only ever moves the pool slowly: it must hold for "wait" seconds,
# the pool then fades over "fade_s", and nothing turns it round again within "hold". So it cannot blink as you pass things (dimming by
# the distance to what stands ahead did, at every edge).
# Plants in the pool are lit on both sides (Depot6Trees.pool()): seen from behind they stood in it as black cut-outs.
# No pool at all in the places of "not_in": the cellar has the stove's light.
# A child of the player's own light: it is out whenever that is (switched off, hidden hands, a map), and stealth, which skips
# lights under the player, never counts it (player_stealth.gd).
extends SpotLight3D

var cfg: Dictionary = Night.part("ground")
var clear := 1.0            # how much of the pool is there for what stands in the way, 0..1; moves slowly
var _shut := false          # something solid stands between the torch and the pool's place
var _wish_s := 0.0          # for how long the sight lines have said otherwise
var _since_s := INF         # since the last change
var _fresh := true          # just switched on: no fading in
var _not_here := false
var _on_plants := 0.0
var _own: Array[RID] = []   # the player's own body: no sight line stops at it

func _init() -> void:
	name = "TorchGround"
	top_level = true        # aimed by the horizon, not by the gaze: the pool lies still while you nod
	process_priority = 10   # after everybody who puts the torch somewhere (player.gd, fp_arms.gd, bike_hands.gd)
	light_color = Palette.TORCH_BULB
	light_specular = 0.0
	light_cull_mask &= ~(1 << 19)   # not the hand that holds it (player.gd HANDS_LAYER)
	shadow_enabled = false
	light_energy = 0.0
	tune()

func tune() -> void:
	spot_range = float(cfg["range"])
	spot_attenuation = float(cfg["fade"])
	spot_angle = float(cfg["angle"])
	spot_angle_attenuation = float(cfg["edge"])

func _ready() -> void:
	var n := get_parent()
	while n != null and not _not_here:
		_not_here = String(n.name) in (cfg["not_in"] as Array)
		if n is CollisionObject3D:
			_own.append((n as CollisionObject3D).get_rid())
		n = n.get_parent()
	set_physics_process(not _not_here)
	set_process(not _not_here)

func _physics_process(delta: float) -> void:
	var torch := get_parent() as Node3D
	if not torch.is_visible_in_tree():
		_fresh = true
		return
	var ahead := -torch.global_basis.z
	if share(rad_to_deg(asin(clampf(ahead.y, -1.0, 1.0))), cfg) <= 0.0:
		return
	var wish := blocked(torch.global_position, atan2(-ahead.x, -ahead.z))
	if _fresh:
		_fresh = false
		_shut = wish
		clear = 0.0 if wish else 1.0
		_since_s = INF
	_wish_s = _wish_s + delta if wish != _shut else 0.0
	_since_s += delta
	if _wish_s >= float(cfg["wait"]) and _since_s >= float(cfg["hold"]):
		_shut = wish
		_wish_s = 0.0
		_since_s = 0.0
	clear = move_toward(clear, 0.0 if _shut else 1.0, delta / float(cfg["fade_s"]))

## Does something solid stand between the torch and the pool's place? Five sight lines side by side; the ground itself does not count.
## The middle of the beam decides, and most of the lines have to agree: a doorway you walk through leaves the middle free.
func blocked(from: Vector3, yaw: float) -> bool:
	var space := get_world_3d().direct_space_state
	var turn := Basis(Vector3.UP, yaw)
	var hits := 0
	var middle := false
	for i in 5:
		var to := from + turn * Vector3(float(cfg["side"]) * (i - 2) * 0.5, -float(cfg["drop"]), -float(cfg["sight"]))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, WorldLayers.SOLID, _own))
		if not hit.is_empty() and (hit["normal"] as Vector3).y < 0.6:
			hits += 1
			middle = middle or i == 2
	return middle or hits > 2 if _shut else middle and hits > 2

func _process(_delta: float) -> void:
	var torch := get_parent() as Node3D
	if not torch.is_visible_in_tree():
		_plants(0.0)
		return
	var ahead := -torch.global_basis.z
	var gaze := share(rad_to_deg(asin(clampf(ahead.y, -1.0, 1.0))), cfg)
	var there := gaze * smoothstep(0.0, 1.0, clear)
	light_energy = float(cfg["energy"]) * there
	if gaze > 0.0:   # so never straight up or down; also while faded out, so it comes back in its place
		var yaw := atan2(-ahead.x, -ahead.z)
		global_transform = Transform3D(Basis.from_euler(Vector3(-deg_to_rad(float(cfg["dip"])), yaw, 0.0)),
			torch.global_position + Basis(Vector3.UP, yaw) * Vector3(0.0, float(cfg["above"]), -float(cfg["ahead"])))
	_plants(there if light_energy > 0.0 else 0.0)

func _exit_tree() -> void:
	_plants(0.0)

func _plants(there: float) -> void:
	if there != _on_plants or there > 0.0:
		_on_plants = there
		Depot6Trees.pool(global_position, there, Vector2(float(cfg["plants_turn"]), float(cfg["plants_dim"])))

## How much of the pool is there with the torch at this pitch (degrees, down is negative): 1 level, 0 from "down" and from "up" on.
## Downwards it goes as the beam's own light comes onto the ground ("ease" shapes that), so the ground keeps its brightness while you
## lower your gaze (a plain smooth fade left a dark dip on the way).
static func share(pitch: float, numbers: Dictionary) -> float:
	if pitch < 0.0:
		return pow(maxf(0.0, 1.0 - pitch / float(numbers["down"])), float(numbers["ease"]))
	return 1.0 - smoothstep(0.0, float(numbers["up"]), pitch)
