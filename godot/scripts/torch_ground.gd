# The ground a few steps ahead (#1216, a look sample, numbers: data/night.json "ground"). With the gaze level the torch's round beam
# passes over the ground, which stayed black. So the torch also throws a warm pool down there, without a shadow. It is full with
# the torch level and gone when you look down at your feet (the beam itself is there) or up. Tilting the beam alone was tried: it
# took a third of the light off every wall in front of you and the ground still stayed under 7 of 255.
# A child of the player's own light: it is out whenever that is (switched off, hidden hands, a map), and stealth, which skips
# lights under the player, never counts it (player_stealth.gd).
extends SpotLight3D

var cfg: Dictionary = Night.part("ground")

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

func _process(_delta: float) -> void:
	var torch := get_parent() as Node3D
	if not torch.is_visible_in_tree():
		return
	var ahead := -torch.global_basis.z
	light_energy = float(cfg["energy"]) * share(rad_to_deg(asin(clampf(ahead.y, -1.0, 1.0))), cfg)
	if light_energy > 0.0:   # so never straight up or down
		var yaw := atan2(-ahead.x, -ahead.z)
		global_transform = Transform3D(Basis.from_euler(Vector3(-deg_to_rad(float(cfg["dip"])), yaw, 0.0)),
			torch.global_position + Basis(Vector3.UP, yaw) * Vector3(0.0, float(cfg["above"]), -float(cfg["ahead"])))

## How much of the pool is there with the torch at this pitch (degrees, down is negative): 1 level, 0 from "down" and from "up" on.
## Downwards it goes as the beam's own light comes onto the ground ("ease" shapes that), so the ground keeps its brightness while you
## lower your gaze (a plain smooth fade left a dark dip on the way).
static func share(pitch: float, numbers: Dictionary) -> float:
	if pitch < 0.0:
		return pow(maxf(0.0, 1.0 - pitch / float(numbers["down"])), float(numbers["ease"]))
	return 1.0 - smoothstep(0.0, float(numbers["up"]), pitch)
