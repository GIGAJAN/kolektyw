# What is heard in depot 6's empty halls (#1137): four things falling and two machines running, mixed from real CC0 recordings
# (places/depot/sounds/CREDITS.txt), approved by a person. A big hall's echo is already in the files.
extends RefCounted

const Acoustics := preload("res://scripts/acoustics.gd")

const KINDS := ["spanner", "nut", "pipe", "tin"]
const MACHINES := ["lathe", "press"]  # seamless loops (their import has loop on)
const FILE := "res://places/depot/sounds/clank_%s.ogg"
const DRY := "Dry"  # prefix of the wall buses that skip the room

static func stream(kind: String) -> AudioStream:
	if not KINDS.has(kind) and not MACHINES.has(kind):
		return null
	return load(FILE % kind) as AudioStream

# Where to play it, given the bus Acoustics.muffle chose: through the room's reverb these recordings turn to mud. A clear way
# goes straight to Master; behind walls, a copy of that wall's bus (same low-pass and loudness) that skips the room.
static func dry(bus: StringName) -> StringName:
	if bus == &"Master" or String(bus).begins_with(DRY):
		return bus
	var from := AudioServer.get_bus_index(bus)
	if bus == Acoustics.BUS or from < 0:
		return &"Master"
	var copy := StringName(DRY + String(bus))
	if AudioServer.get_bus_index(copy) < 0:
		AudioServer.add_bus()
		var added := AudioServer.bus_count - 1
		AudioServer.set_bus_name(added, copy)
		AudioServer.set_bus_send(added, &"Master")
		AudioServer.add_bus_effect(added, AudioServer.get_bus_effect(from, 0).duplicate())
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(copy), AudioServer.get_bus_volume_db(from))
	return copy
