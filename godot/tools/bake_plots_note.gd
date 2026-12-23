# Bakes the picture of the note on the allotments' gate (#1010). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_plots_note.gd
# Writes materials/plots/gate_note.png and gate_note_after.png (#868); afterwards run `godot --headless --path godot --import`, then test/plots_heat_test.gd.
extends SceneTree

const Art := preload("res://scripts/plots/plots_note_art.gd")

func _initialize() -> void:
	Art.paint().save_png(ProjectSettings.globalize_path(Art.FILE))
	Art.paint(Art.config_after()).save_png(ProjectSettings.globalize_path(Art.FILE_AFTER))
	print("BAKE_PLOTS_NOTE OK")
	quit()
