# The fixture's sounds lie next to it, not under res://places/ (#822).
extends "res://scripts/place_sounds.gd"

func _load(file: String) -> AudioStream:
	return load("res://test/fixtures/testBuilding/sounds/%s.wav" % file) as AudioStream
