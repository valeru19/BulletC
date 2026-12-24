## Ловушки и опасности по таблице архетипа.
## Вызывает штамп арены. План дверей — plan.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends RefCounted

const Archetypes := preload("res://scripts/data/archetypes.gd")
const StampCover := preload("res://scripts/world/room/stamp_cover.gd")


static func spread(built: Dictionary, rng: RandomNumberGenerator, plan: Dictionary) -> void:
	var radius: int = int(built.get("radius", 6))
	var blocked: Dictionary = built.get("blocked", { })
	var open: Array[Vector2i] = []
	var mask: Dictionary = built.get("mask", { })
	var cells: Array = mask.keys() if not mask.is_empty() else []
	if cells.is_empty():
		for z: int in range(-radius + 2, radius - 1):
			for x: int in range(-radius + 2, radius - 1):
				cells.append(Vector2i(x, z))
	var zone_of: Dictionary = built.get("zone_of", { })
	var start_room := int(built.get("start_room", -1))
	for cell: Vector2i in cells:
		var x: int = cell.x
		var z: int = cell.y
		if blocked.has(cell) or StampCover.reserved(x, z, radius, plan):
			continue
		if StampCover.near_player(x, z, radius, plan):
			continue
		if not mask.is_empty() and not mask.has(cell):
			continue
		if not zone_of.is_empty():
			if not zone_of.has(cell):
				continue
			var zi := int(zone_of[cell])
			if zi < 0 or zi == start_room:
				continue
		open.append(cell)
	var kinds: Array = Archetypes.plan(StringName(built.get("archetype", &""))).get("hazards", [])
	if open.size() < kinds.size():
		for cell: Vector2i in cells:
			if open.has(cell) or blocked.has(cell):
				continue
			if not mask.is_empty() and not mask.has(cell):
				continue
			if not zone_of.is_empty() and int(zone_of.get(cell, 0)) < 0:
				continue
			open.append(cell)
			if open.size() >= kinds.size() + 4:
				break
	var hazards: Array = []
	for kind: StringName in kinds:
		if open.is_empty():
			break
		var spot: Vector2i = open[rng.randi() % open.size()]
		open.erase(spot)
		hazards.append({ "x": spot.x, "z": spot.y, "kind": kind })
	var want_turret: bool = bool(Archetypes.plan(StringName(built.get("archetype", &""))).get(
			"turret",
			false,
		))
	built["hazards"] = hazards
	built["gate"] = { }
	built["switch"] = { }
	built["turret"] = { }
	if want_turret:
		var gate_z: int = -radius + 2
		var switch_cell: Vector2i = Vector2i(3, gate_z + 2)
		var turret_cell: Vector2i = Vector2i(radius - 2, 1)
		var best_switch: int = 99
		var best_turret: int = 99
		for cell: Vector2i in open:
			var switch_distance: int = absi(cell.x - 3) + absi(cell.y - (gate_z + 2))
			if switch_distance < best_switch:
				best_switch = switch_distance
				switch_cell = cell
			var turret_distance: int = absi(cell.x - (radius - 2)) + absi(cell.y - 1)
			if turret_distance < best_turret:
				best_turret = turret_distance
				turret_cell = cell
		built["gate"] = { "x": 0, "z": gate_z }
		built["switch"] = { "x": switch_cell.x, "z": switch_cell.y }
		built["turret"] = { "x": turret_cell.x, "z": turret_cell.y }
