# Depot 6: spawns the patrolling guards (#538) from data/depot6/guards.json once the walkable mesh is baked
# (Depot6Nav, #535). The builder starts it with one line; it adds itself as the node "Guards". Turn guards off or down to one
# in the json ("enabled", "count"). The guards themselves: scripts/npc/guard_patrol.gd.
class_name Depot6Guards
extends Node

const GameData := preload("res://scripts/game_data.gd")

signal spawned

var guards: Array[GuardPatrol] = []
var done := false   # spawning is finished (also true when guards are off), read by the test

# `builder` = the depot6 builder (it owns `nav`).
func start(builder: Node3D) -> void:
	name = "Guards"
	builder.add_child(self)
	var cfg := GameData.load_data("depot6/guards")
	var nav: Depot6Nav = builder.nav
	if bool(cfg.get("enabled", true)) and int(cfg.get("count", 99)) > 0:
		if not nav.ready_ok:
			await nav.nav_ready   # baked on a worker thread, about a second
		if nav.ready_ok:
			var list: Array = cfg.get("guards", [])
			var n := mini(int(cfg.get("count", list.size())), list.size())
			for i in n:
				var g := GuardPatrol.create(list[i], cfg["tuning"], bool(cfg.get("night", true)))
				add_child(g)
				guards.append(g)
		else:
			push_warning("Depot6Guards: no walkable mesh, no guards")
	done = true
	spawned.emit()
