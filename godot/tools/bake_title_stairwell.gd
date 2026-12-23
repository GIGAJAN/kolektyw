# Bakes the pictures of the title stairwell (#655). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_title_stairwell.gd [-- name ...]
# Writes materials/title/*.png; afterwards run `godot --headless --path godot --import`, then test/title_stairwell.gd.
extends SceneTree

const Art := preload("res://scripts/title_stairwell_art.gd")
const CabinetArt := preload("res://scripts/title_cabinet_art.gd")  # what is inside the fuse cabinet (#671)
const MoreArt := preload("res://scripts/title_cabinet_more_art.gd")  # its comfort box and the list of keys (#672)
const BoardArt := preload("res://scripts/title_board_art.gd")  # the notice board, the key and the padlock (#673)
const MailArt := preload("res://scripts/title_mail_art.gd")  # the mailboxes and what is stuck on them (#674)
const GateArt := preload("res://scripts/title_gate_art.gd")  # the plate and the puddles of the title at the allotment gate (#1049)

func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Art.DIR))
	var t0 := Time.get_ticks_msec()
	for art: GDScript in [Art, CabinetArt, MoreArt, BoardArt, MailArt, GateArt]:
		for n: String in art.NAMES:
			if only.is_empty() or only.has(n):
				art.paint(n).save_png(ProjectSettings.globalize_path(Art.DIR + n + ".png"))
	print("BAKE_TITLE_STAIRWELL OK %d ms" % (Time.get_ticks_msec() - t0))
	quit()
