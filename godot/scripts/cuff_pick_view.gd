# Picking your own handcuffs, seen (#955): the left wrist with its bracelet close to your eyes, the bent wire in the fingers of the right
# hand. The game is wire_pick.gd; everything here only follows its numbers:
#   pos       the wire turns, and the hand goes with it
#   on spot   the wire sinks into the lock, the bracelet jerks and then trembles; the toothed arm creeps out of it click by click
#   strain    the finger tips go red, tremble and bend the wire
#   end       the bracelet springs open, or the wire snaps
extends "res://scripts/cuff_hands_view.gd"

var angle := 0.0          # degrees the wire is turned now
var out_m := 0.0          # how far it stands out of the lock
var jaw := 0.0            # degrees the toothed arm is out
var red := 0.0            # 0..1 blood in the finger tips
var _lock := Transform3D.IDENTITY   # the keyhole: +z out of it
var _grip := Vector3.ZERO           # what the fingers hold, in the wire's space
var _right := Basis.IDENTITY
var _tip: MeshInstance3D
var _arm: MeshInstance3D
var _inside := false
var _twitch := 9.0        # seconds since the last jerk

func _init() -> void:
	super("PICK")

func build() -> void:
	left = cuffed_hand(self, "L", HandMesh.skin())
	right = cuffed_hand(self, "R", skin)
	left.basis = turned(v3(cfg["leftFingers"]), v3(cfg["leftBack"]))
	left.position = v3(cfg["keyhole"]) - left.basis * Steel.KEYHOLE
	_right = turned(v3(cfg["rightFingers"]), v3(cfg["rightBack"]))
	_grip = Vector3(0.003, -0.060, 0.030)
	var out := left.basis.z
	var down := Vector3(sin(deg_to_rad(float(cfg["baseDeg"]))), -cos(deg_to_rad(float(cfg["baseDeg"]))), 0.0).slide(out).normalized()
	_lock = Transform3D(Basis((-down).cross(out), -down, out), v3(cfg["keyhole"]))
	_tip = thing(self, Steel.wire_tip(), steel)
	_arm = thing(self, Steel.wire_arm(), steel)
	links = many(self, Steel.link(), steel, Steel.LINKS)
	out_m = float(cfg["looseM"])

func show_end() -> float:
	return float(cfg["showSprung"])

func place(dt: float) -> void:
	var swing := float(cfg["swingDeg"])
	var force := 0.0
	if ended == "" and is_instance_valid(game):
		angle = lerpf(-swing, swing, float(game.get("pos")))
		var now: bool = game.call("in_sweet_spot")
		if now and not _inside:
			_twitch = 0.0
		_inside = now
		out_m = lerpf(out_m, 0.0 if now else float(cfg["looseM"]), 1.0 - exp(-dt / float(cfg["seatSeconds"])))
		var part := clampf(float(game.get("held")) / float((game.get("cfg") as Dictionary)["holdSeconds"]), 0.0, 1.0)
		jaw = float(cfg["jawDeg"]) * floorf(part * float(cfg["steps"])) / float(cfg["steps"])
		force = 1.0 if float(game.get("strain")) > 0.0 else 0.0
	red = 1.0 if force > 0.0 else maxf(0.0, red - dt / float(cfg["flushFade"]))
	skin.set_shader_parameter("force", red)
	_twitch += dt
	var jerk := exp(-_twitch * 9.0) * sin(_twitch * 46.0 + 0.6) * float(cfg["twitchDeg"])
	var fine := _shiver(float(cfg["holdShakeM"])) if _inside and ended == "" else Vector3.ZERO
	var away := Vector3.ZERO
	if ended == "opened":
		jaw = lerpf(jaw, float(cfg["sprungDeg"]), 1.0 - exp(-dt * 26.0))
		jerk += exp(-since * 7.0) * sin(since * 38.0) * 7.0 + float(cfg["sprungTurnDeg"]) * smoothstep(0.03, 0.22, since)
		away = Vector3(0.040, -0.03, 0.02) * smoothstep(0.05, 0.4, since)
	elif ended == "broke":
		away = Vector3(0.045, -0.05, 0.02) * smoothstep(0.0, 0.12, since)
	(left.get_node("Ring") as Node3D).transform = _about_ring(deg_to_rad(jerk), deg_to_rad(float(cfg["sprungTiltDeg"])) * smoothstep(0.05, 0.25, since) if ended == "opened" else 0.0)
	left.position = v3(cfg["keyhole"]) - left.basis * Steel.KEYHOLE + fine
	swing_jaw(0, jaw)
	# the wire turns in the keyhole, leaning when it is forced
	var hurt := _hurt()
	var tremble := _shiver(float(cfg["forceShakeM"]) * red) + fine
	var bend := float(cfg["forceBendDeg"]) * red * signf(sin(angle * 0.7) + 0.01)
	var at := _lock * Transform3D(Basis(Vector3.BACK, deg_to_rad(angle)), Vector3(0.0, 0.0, out_m))
	var crank := _lock * Transform3D(Basis(Vector3.BACK, deg_to_rad(angle + bend)), Vector3(0.0, 0.0, out_m))
	var lock_jerk := Transform3D(Basis.IDENTITY, fine)
	_tip.transform = lock_jerk * at
	_arm.transform = Transform3D(Basis.IDENTITY, away + tremble + hurt) * crank
	if ended == "opened":
		_tip.transform = Transform3D(Basis.IDENTITY, away) * at
	right.basis = Basis(_lock.basis.z, deg_to_rad((angle + bend) * float(cfg["handFollows"]))) * _right
	right.position = _arm.transform * _grip - right.basis * v3(cfg["pinch"])
	_hang_chain(eye_of(left, 1.0), eye_of(right, -1.0))

func _shiver(m: float) -> Vector3:
	return Vector3(_rng.randf_range(-m, m), _rng.randf_range(-m, m), _rng.randf_range(-m, m) * 0.5)

# Hurt arms (#766) make the wire hand wander, as they do the torch.
func _hurt() -> Vector3:
	var h: Node = game.get("_health") if is_instance_valid(game) else null
	if h == null or not h.has_method("shake_deg"):
		return Vector3.ZERO
	return Vector3(sin(age * 7.3), sin(age * 9.1 + 1.0), 0.0) * float(h.call("shake_deg")) * 0.0012

# The bracelet is loose on the wrist: it turns round it a little.
static func _about_ring(a: float, tilt := 0.0) -> Transform3D:
	var c := Vector3(0.0, Steel.RING_Y, Steel.RING_Z)
	return Transform3D(Basis.IDENTITY, c) * Transform3D(Basis(Vector3.RIGHT, tilt) * Basis(Vector3.UP, a), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -c)

# The chain hangs between the two bracelets; it is always as long as it is.
func _hang_chain(a: Vector3, b: Vector3) -> void:
	var length := Steel.LINKS * Steel.PITCH
	var sag := sqrt(maxf(0.0, 0.375 * a.distance_to(b) * (length - a.distance_to(b))))
	var on := func(t: float) -> Vector3: return a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
	for i in Steel.LINKS:
		var t := (i + 0.5) / Steel.LINKS
		links.set_instance_transform(i, link_at(i, on.call(t), on.call(t + 0.06) - on.call(t - 0.06)))
