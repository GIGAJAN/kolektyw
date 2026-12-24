# Bakes the picture of the note on the allotments' gate (#1010). Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_plots_note.gd
# Writes materials/plots/gate_note.png and gate_note_after.png (#868); afterwards run `godot --headless --path godot --import`, then test/plots_heat_test.gd.
extends SceneTree

const Art := preload("res://scripts/plots/plots_note_art.gd")
const CartNote := preload("res://scripts/plots/plots_cart_note_art.gd")  # the price by the wrecked cart (#1050)

func _initialize() -> void:
	Art.paint().save_png(ProjectSettings.globalize_path(Art.FILE))
	Art.paint(Art.config_after()).save_png(ProjectSettings.globalize_path(Art.FILE_AFTER))
	CartNote.paint("cart_note").save_png(ProjectSettings.globalize_path(CartNote.DIR + "cart_note.png"))
	print("BAKE_PLOTS_NOTE OK")
	quit()
