# The name tools/bake_place.gd puts on the cellar's "HeatMeter" node. The strip of tape it used to be is gone (#683): Heat is read
# from the cellar itself, see heat_signs.gd. (In a scene baked while this script was a CanvasLayer the node has no script at
# all, so police_raid.gd hangs the signs up there.)
extends "res://scripts/heat_signs.gd"
