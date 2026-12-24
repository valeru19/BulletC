## Опасности по архетипу, не по пулу биома. Турель только в пультовой и на участке.
## Док: docs/DESIGN_BIBLE.md › 1. Шкала, объекты, сложность. Проверка, в игру не входит
extends SceneTree

const Layout := preload("res://scripts/world/room/layout.gd")
const Archetypes := preload("res://scripts/data/archetypes.gd")
const Config := preload("res://scripts/data/config.gd")


func _init() -> void:
	var bad := 0
	var total := 0
	for biome: int in Config.MAP_FLOOR_COUNT:
		for seed_index: int in 24:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_index + 50 + biome * 19
			var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
			total += 1
			var id := StringName(built.get("archetype", &""))
			var plan: Dictionary = Archetypes.plan(id)
			var want: Array = plan.get("hazards", [])
			var hazards: Array = built.get("hazards", [])
			# Было: spread по квадрату. Стало: не в стартовой и не в коридоре. Причина: G1.
			if hazards.size() != want.size():
				bad += 1
				continue
			for index: int in want.size():
				if StringName(hazards[index].get("kind")) != StringName(want[index]):
					bad += 1
			var turret_cell: Dictionary = built.get("turret", { })
			var turret := not turret_cell.is_empty()
			if turret != bool(plan.get("turret", false)):
				bad += 1
	print("HAZARD total=%d bad=%d" % [total, bad])
	if bad != 0:
		push_error("опасности архетипа разъехались")
		quit(1)
		return
	print("HAZARD_EXIT 0")
	quit(0)
