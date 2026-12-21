## Опасности не вылезают из пула своего биома, рубильник и створ есть в каждой арене.
## Док: docs/DESIGN_BIBLE.md › 1. Шкала, этажи, сложность. Проверка, в игру не входит
## Путеводитель: docs/CODE_GUIDE.md.
extends SceneTree

const Layout := preload("res://scripts/world/layout.gd")
const Biomes := preload("res://scripts/data/biomes.gd")
const Config := preload("res://scripts/data/config.gd")


func _init() -> void:
	var bad := 0
	var total := 0
	var moods: Dictionary = { }
	for biome: int in Config.MAP_FLOOR_COUNT:
		moods[Biomes.mood(biome)] = true
		var allowed: Array = Biomes.hazards(biome)
		for seed_index: int in 24:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_index + 50 + biome * 19
			var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
			total += 1
			if (
				built.get("switch", { }).is_empty() or built.get("gate", { }).is_empty()
				or built.get("turret", { }).is_empty()
			):
				bad += 1
			var hazards: Array = built.get("hazards", [])
			if hazards.is_empty():
				bad += 1
			for hazard: Dictionary in hazards:
				if not allowed.has(hazard.get("kind")):
					bad += 1
	print("HAZARD total=%d bad=%d moods=%d" % [total, bad, moods.size()])
	if bad != 0 or moods.size() < 3:
		push_error("биомы или опасности разъехались")
		quit(1)
		return
	print("HAZARD_EXIT 0")
	quit(0)
