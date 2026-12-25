# A guard's words over his head (GuardBrain.speech_bubble). A line of the pair (#1105) is for you to read from where you hide:
# past `readM` it grows with the distance to the camera, so the pixel letters keep their size on the screen up to the range
# where they fade out. "Spadaj." is said to your face and stays as it is (grows = false).
extends Label3D

const READ_M := 2.6   # m: as large on the screen farther off as it is here

const HEAD_TOP := 2.0   # m: the Polish hangs down from the label's own point, so that rises as the letters grow
const HANG := 0.24      # m: two lines of it

var grows := false

func _process(_dt: float) -> void:
	if not visible:
		return
	var cam := get_viewport().get_camera_3d()
	var k := 1.0
	if grows and cam != null:
		k = maxf(1.0, cam.global_position.distance_to(global_position) / READ_M)
	scale = Vector3.ONE * k
	if grows:
		position.y = HEAD_TOP + HANG * k
