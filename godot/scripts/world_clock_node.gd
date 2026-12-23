# Autoload "WorldClock": ticks the world clock while the game runs (stops when the tree is paused: title / Esc menu).
# Nothing is written on the screen (#952): the time is on your wristwatch (V), the date under the pause watch.
extends Node

const Logic := preload("res://scripts/world_clock.gd")
const RaidWatch := preload("res://scripts/raid_watch.gd")

var watch: RaidWatch   # the everyday arm, built the first time you ask for the time
var _gs: Node

func _ready() -> void:
	_gs = get_node("/root/GameState")

# An input event, not _process: the clock stands still in the sample places, the watch still comes up there.
func _unhandled_input(event: InputEvent) -> void:
	if watch == null and InputMap.has_action("watch") and event.is_action_pressed("watch"):
		watch = RaidWatch.new()
		watch.name = "Watch"
		add_child(watch)

func _process(delta: float) -> void:
	Logic.advance(_gs, delta * Logic.minutes_per_second())

# Trips and the like: add minutes by hand.
func add_minutes(minutes: float) -> void:
	Logic.advance(_gs, minutes)
