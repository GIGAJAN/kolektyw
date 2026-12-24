# The movement profiles (#1074): measures the player in both and checks "thief" against its targets and "classic" against
# the game as it was before the profiles (numbers measured on that code; the bob since the fix of #1076). Prints both as a table.
#   godot --headless --path godot -s res://test/move_profile_test.gd --fixed-fps 60   -> MOVE PROFILE OK
extends SceneTree

const Measure := preload("res://test/move_measure.gd")
const GameData := preload("res://scripts/game_data.gd")
const MoveProfile := preload("res://scripts/move_profile.gd")

# name: [classic as measured before #1074, tolerance, thief lowest, thief highest]
const WANT := {
	"walk_speed_up_s": [0.067, 0.02, 0.0, 0.15], "run_speed_up_s": [0.1, 0.02, 0.0, 0.15],
	"walk_stop_s": [0.05, 0.02, 0.0, 0.1], "run_stop_s": [0.083, 0.02, 0.0, 0.1],
	"walk_stop_m": [0.056, 0.02, 0.0, 0.2], "run_stop_m": [0.175, 0.03, 0.0, 0.3],
	"walk_speed": [4.0, 0.02, 3.98, 4.02], "run_speed": [6.5, 0.02, 6.48, 6.52], "crouch_speed": [2.9, 0.02, 2.2, 2.92],
	"reverse_s": [0.133, 0.02, 0.0, 0.15],
	"strafe_share": [1.0, 0.01, 0.99, 1.01], "back_share": [1.0, 0.01, 0.85, 1.01],
	"air_sideways_m": [2.214, 0.1, 1.5, 2.5], "jump_height_m": [0.668, 0.03, 0.6, 0.75],
	"jump_walk_m": [2.601, 0.1, 2.4, 2.8], "jump_run_m": [4.226, 0.15, 4.0, 4.4],
	"coyote_s": [0.117, 0.02, 0.08, 0.13], "jump_buffer_s": [0.083, 0.02, 0.06, 0.13],
	"climb_highest_m": [1.8, 0.01, 1.79, 2.0], "climb_0.6_s": [0.433, 0.03, 0.2, 0.45],
	"climb_1.0_s": [0.517, 0.03, 0.5, 0.7], "climb_1.8_s": [0.983, 0.03, 0.5, 0.7],
	"auto_step_m": [0.4, 0.01, 0.4, 0.5],
	"crouch_in_s": [0.267, 0.02, 0.1, 0.2], "crouch_out_s": [0.267, 0.02, 0.1, 0.2],
	"lean_side_m": [0.7, 0.02, 0.65, 0.8], "lean_fwd_m": [0.7, 0.02, 0.65, 0.8],
	"lean_side_s": [0.233, 0.02, 0.0, 0.2], "lean_fwd_s": [0.233, 0.02, 0.0, 0.2],
	"mouse_100_counts_deg": [6.303, 0.02, 6.2, 6.4],
	"bobs_per_step": [1.0, 0.1, 0.9, 1.1], "bob_low_at_step_m": [0.018, 0.004, 0.012, 0.025],
	"strafe_roll_deg": [0.0, 0.05, 1.0, 1.5],
	"walk_stop_dip_m": [0.0, 0.002, 0.0, 0.002], "run_stop_dip_m": [0.0, 0.002, 0.02, 0.05],
	"land_dip_2m_m": [0.069, 0.01, 0.07, 0.11], "sprint_fov_deg": [6.0, 0.1, 4.0, 6.1],
}

var _fails: Array[String] = []

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	# With nothing asked for, the game plays "thief" (decided 2026-12-24); "classic" stays selectable.
	if OS.get_cmdline_user_args().is_empty() and MoveProfile.active() != "thief":
		_fails.append("the default profile is '%s', not thief" % MoveProfile.active())
	var got := {}
	for profile in ["classic", "thief"]:
		var mm := Measure.new(self)
		await mm.open(profile)
		got[profile] = await mm.measure()
		await mm.close()
	print("%-22s %9s %9s   thief target" % ["", "classic", "thief"])
	for k: String in WANT:
		var w: Array = WANT[k]
		var c: float = got["classic"].get(k, -1.0)
		var t: float = got["thief"].get(k, -1.0)
		print("%-22s %9.3f %9.3f   %.2f .. %.2f" % [k, c, t, w[2], w[3]])
		if absf(c - float(w[0])) > float(w[1]):
			_fails.append("classic %s is %.3f, was %.3f" % [k, c, w[0]])
		if t < float(w[2]) - 0.001 or t > float(w[3]) + 0.001:
			_fails.append("thief %s is %.3f, want %.3f..%.3f" % [k, t, w[2], w[3]])
	# The stealth bar, the guards and the hands read the speeds from PLAYER: a profile with its own would fool them.
	var data: Dictionary = GameData.load_data("player")
	for name: String in data["MOVE_PROFILES"]:
		if data["MOVE_PROFILES"][name] is Dictionary:
			for k in ["walkSpeed", "runSpeed", "crouchSpeed", "radius", "eyeHeight"]:
				if (data["MOVE_PROFILES"][name] as Dictionary).has(k):
					_fails.append("profile %s overrides %s: player_stealth.gd and fp_sway.gd would not see it" % [name, k])
	if _fails.is_empty():
		print("MOVE PROFILE OK")
		quit(0)
	else:
		print("MOVE PROFILE FAIL: " + "; ".join(_fails))
		quit(1)
