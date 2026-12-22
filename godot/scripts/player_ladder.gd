# Ladder climbing state of the player (helper of player.gd, like player_slide.gd). Port of climbStep / startClimb
# in src/raid/playerControls.js. While active the body is held on the climbing line (no physics, no gravity):
# W up, S down, E lets go. player.gd does the capsule, the camera and the step sound.
extends RefCounted

enum Result { NONE, TOP, BOTTOM, LET_GO }

var active := false
var ladder: Node3D = null    # a Ladder (scripts/ladder.gd): base, top_y, face, exit
var stepped := 0.0           # metres climbed since the last step sound

var _climb_speed: float
var _was_e := true           # E edge detection: the press that grabbed the ladder must not also let go

func _init(cfg: Dictionary) -> void:
	_climb_speed = float(cfg["climbSpeed"])

# Grab: from the ground you start at the bottom, from the walkway at the top (over the edge, onto the rungs).
func start(body: CharacterBody3D, l: Node3D) -> void:
	ladder = l
	active = true
	stepped = 0.0
	_was_e = true
	var base: Vector3 = l.base
	var y := body.global_position.y
	if y > (base.y + l.top_y) * 0.5:
		y = l.top_y - 0.05
	y = clampf(y, base.y, l.top_y)
	body.global_position = Vector3(base.x, y, base.z)
	body.velocity = Vector3.ZERO
	body.rotation.y = atan2(-l.face.x, -l.face.z)  # look at the rungs

func stop() -> void:
	active = false
	ladder = null

# One physics tick. `dir`: +1 up, -1 down, 0 still. `load_slow`: 0..1 (a heavy bag makes it harder).
# `time_factor`: hurt legs take this many times longer (player_health.gd).
func tick(body: CharacterBody3D, delta: float, dir: float, e_down: bool, load_slow := 0.0, time_factor := 1.0) -> int:
	var let_go := e_down and not _was_e
	_was_e = e_down
	body.velocity = Vector3.ZERO
	if let_go:
		stop()
		return Result.LET_GO
	var l := ladder
	var base: Vector3 = l.base
	var health := body.get_node_or_null("Health")
	var arms := 1.0 if health == null else float(health.arm_climb_factor())  # hurt arms (#766)
	var dy := dir * _climb_speed * (1.0 - 0.3 * load_slow) * delta * arms / time_factor
	var y := body.global_position.y + dy
	stepped += absf(dy)
	if dir > 0.0 and y >= l.top_y:  # up and over the edge
		body.global_position = l.exit + Vector3(0.0, 0.02, 0.0)
		stop()
		return Result.TOP
	if dir < 0.0 and y <= base.y:  # down at the bottom: step off
		body.global_position = Vector3(base.x, base.y, base.z)
		stop()
		return Result.BOTTOM
	body.global_position = Vector3(base.x, y, base.z)
	return Result.NONE
