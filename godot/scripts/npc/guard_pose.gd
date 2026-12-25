# The poses of the railway guard (#534): turns a set of pose weights into joint angles.
# The gait is ported from animateGuard() in src/raid/guardModel.js: an uneven step from the bad knee, a slow
# drunk sway that never stops, the head lolling a beat behind the body, the torch arm held out in front.
#
# Angles are the JS ones (model frame, +Z forward): a negative rotation.x swings a leg or arm FORWARD,
# a positive one bends the trunk or tips the head forward.
#
# RailwayGuard blends the weights (0..1) between states, so every pose fades into the next one without a snap:
#   gait   legs and arms swing (walk)       run    the same, bigger and faster, leaning forward
#   scan   head and shoulders sweep side to side (look_around)
#   crouch knees bent, trunk bent forward, torch aimed low ahead
#   raise  torch arm lifted to eye line, beam straight ahead (shine_torch)
#   cuff   both arms reach forward-down with the cuffs in the right hand
#   stagger  a blow to the head: he sways on soft knees, head down, right hand to it, the torch hanging low
#   smoke  a tired man at ease: both arms hang, back rounded, weight on the good leg, the other knee loose (#1105)
class_name GuardPose
extends RefCounted

const WEIGHTS := ["gait", "run", "scan", "crouch", "raise", "cuff", "stagger", "smoke"]

# Which weights each state wants at 1 (every other weight goes to 0).
# net_guards.gd sends the INDEX of the state: add new ones at the end only.
const STATE_WEIGHTS := {
	"idle": {},
	"walk": {"gait": 1.0},
	"run": {"gait": 1.0, "run": 1.0},
	"look_around": {"scan": 1.0},
	"crouch_look": {"crouch": 1.0, "scan": 0.2},
	"shine_torch": {"raise": 1.0},
	"cuff": {"cuff": 1.0},
	"stagger": {"stagger": 1.0},
	"smoke": {"smoke": 1.0},
}

const CROUCH_HIP := -1.0       # thighs forward
const CROUCH_KNEE := 1.7       # shins back
const CROUCH_UPPER := 0.5      # trunk bent forward over the hips
const CROUCH_ARM := -0.9       # torch arm half forward, torch pointing low
const CROUCH_TILT := 1.35
const CUFF_ARM_L := -1.1
const CUFF_ARM_R := -1.25
const CUFF_TILT := 1.1         # torch level while the arm reaches
const SCAN_SPEED := 0.9        # radians per second of the sweep
const STAGGER_ARM := -0.12     # torch arm hanging, beam on the ground near his feet
const STAGGER_TILT := 0.9
const STAGGER_KNEE := 0.35     # soft knees
const SMOKE_ARM := -0.14       # torch arm hanging straight down from the rounded shoulders
const SMOKE_TILT := 1.35       # the dark torch points at the ground
const SMOKE_HIP := -0.32       # the resting leg, eased a little ahead
const SMOKE_KNEE := 0.36
const SMOKE_SLUMP := 0.13      # rounded back; the head stays up
const SMOKE_TURN := -0.16      # one shoulder ahead of the other: he does not stand to attention
const SMOKE_SINK := 0.01       # half of what the bent knee lifts that boot

static func target_weights(state: String) -> Dictionary:
	var out := {}
	var want: Dictionary = STATE_WEIGHTS[state]
	for k in WEIGHTS:
		out[k] = float(want.get(k, 0.0))
	return out

# The arm angle that lifts the fist to eye line (a little above horizontal; depends on the body).
static func raise_arm(v: Dictionary) -> float:
	var reach := float(v.armLen) + 0.12
	var rise := clampf((float(v.headY) - float(v.shoulderY) - 0.02) / reach, -0.9, 0.9)
	return -(PI / 2.0 + asin(rise))

# How far the body sinks in the crouch so the boots stay on the floor (hips come down, legs fold).
static func crouch_drop(v: Dictionary) -> float:
	var half := float(v.legLen) / 2.0
	return float(v.legLen) - half * (cos(CROUCH_HIP) + cos(CROUCH_HIP + CROUCH_KNEE))

# The right arm to his head: {x, z} angles that point it from the shoulder at the forehead, and `len`, the share of its length
# that reaches there. The arm has no elbow, so a shortened one stands for a bent one.
static func clutch_arm(v: Dictionary) -> Dictionary:
	var to := Vector3(float(v.headR) * 0.6 - float(v.shoulderX), float(v.headY) + float(v.headR) * 0.6 - float(v.shoulderY), 0.03 + float(v.headR) * 0.9)
	var d := to.normalized()
	return {"x": atan2(-d.z, -d.y), "z": asin(d.x), "len": to.length() / (float(v.armLen) + 0.035)}

## Joint angles for the blended weights `w`, gait phase `phase` and sway time `t`.
static func compute(w: Dictionary, phase: float, t: float, v: Dictionary) -> Dictionary:
	var gait: float = w.gait
	var run: float = w.run
	var scan: float = w.scan
	var crouch: float = w.crouch
	var raise: float = w.raise
	var cuff: float = w.cuff
	var stagger: float = w.stagger
	var smoke: float = w.smoke
	var s := sin(phase)
	var c := cos(phase)
	var o := {}

	# Legs: the left leg swings 0.52 and the right one only 0.30: the bad knee. Running swings both further.
	o["legL_x"] = gait * s * lerpf(0.52, 0.85, run) + crouch * CROUCH_HIP - stagger * STAGGER_KNEE * 0.5
	o["legR_x"] = gait * -s * lerpf(0.30, 0.55, run) + crouch * CROUCH_HIP - stagger * STAGGER_KNEE * 0.5 + smoke * SMOKE_HIP
	# The knee folds while its leg swings forward; the bad one stays stiffer.
	var flex := lerpf(0.45, 0.8, run)
	o["kneeL"] = gait * flex * maxf(0.0, -c) + crouch * CROUCH_KNEE + stagger * STAGGER_KNEE
	o["kneeR"] = gait * flex * 0.55 * maxf(0.0, c) + crouch * CROUCH_KNEE + stagger * STAGGER_KNEE + smoke * SMOKE_KNEE
	# Keep the boot flat on the floor while crouching.
	o["footL"] = -(float(o["legL_x"]) + float(o["kneeL"])) * minf(1.0, crouch + stagger)
	o["footR"] = -(float(o["legR_x"]) + float(o["kneeR"])) * minf(1.0, crouch + stagger + smoke)

	# The dip is deeper on the bad leg, so the limp reads from a distance and in footsteps.
	var dip := maxf(0.0, -s) * 0.030 + maxf(0.0, s) * 0.012
	var breath := sin(t * 1.7)
	o["body_y"] = -gait * dip * lerpf(1.0, 1.8, run) - crouch * crouch_drop(v) - smoke * SMOKE_SINK + breath * 0.004
	o["body_z"] = sin(t * 1.25) * 0.038 + stagger * sin(t * 3.4) * 0.11   # the drunk sway, always; much worse after a blow
	o["body_x"] = sin(t * 0.7) * 0.016 + run * 0.05 + stagger * sin(t * 2.3) * 0.08
	o["upper_x"] = crouch * CROUCH_UPPER + run * 0.14 + cuff * 0.12 + stagger * 0.3 + smoke * SMOKE_SLUMP + breath * 0.012
	var sweep := sin(t * SCAN_SPEED)
	o["upper_y"] = scan * 0.45 * sweep + smoke * SMOKE_TURN

	# Arms: the torch arm stays out in front; the baton arm swings against the left leg.
	var raise_x := raise_arm(v)
	o["armL_x"] = GuardBody.TORCH_ARM + gait * s * lerpf(0.06, 0.12, run) \
		+ raise * (raise_x - GuardBody.TORCH_ARM) + crouch * (CROUCH_ARM - GuardBody.TORCH_ARM) \
		+ cuff * (CUFF_ARM_L - GuardBody.TORCH_ARM) + stagger * (STAGGER_ARM - GuardBody.TORCH_ARM) \
		+ smoke * (SMOKE_ARM - GuardBody.TORCH_ARM)
	var clutch := clutch_arm(v)
	o["armR_x"] = gait * s * lerpf(0.30, 0.85, run) + cuff * CUFF_ARM_R + raise * -0.1 + smoke * -0.10 + stagger * float(clutch.x)
	o["armL_z"] = cuff * 0.30
	o["armR_z"] = cuff * -0.30 + stagger * float(clutch.z)
	o["armR_len"] = lerpf(1.0, float(clutch.len), stagger)
	# The torch tilts in the fist so the beam always ends up where the pose wants it.
	o["torch_tilt"] = GuardBody.TORCH_TILT + raise * (-raise_x - GuardBody.TORCH_TILT) \
		+ crouch * (CROUCH_TILT - GuardBody.TORCH_TILT) + cuff * (CUFF_TILT - GuardBody.TORCH_TILT) \
		+ stagger * (STAGGER_TILT - GuardBody.TORCH_TILT) + smoke * (SMOKE_TILT - GuardBody.TORCH_TILT)

	# Head: carried forward, lolling a beat behind the body; sweeping when he looks around.
	o["head_x"] = 0.16 - crouch * 0.5 - raise * 0.06 + stagger * 0.2 - smoke * SMOKE_SLUMP * 0.8 + sin(t * 0.9) * 0.015 * (1.0 - crouch)
	o["head_z"] = sin(t * 1.25 - 0.7) * 0.055
	o["head_y"] = sin(t * 0.55) * 0.10 * (1.0 - scan) * (1.0 - stagger) + scan * 0.60 * sin(t * SCAN_SPEED - 0.5)
	return o
