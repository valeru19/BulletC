## Тысяча кодов на биом и размер: арена собирается, доля пересборок ниже 15%, карта доходит до командира.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/world/room/layout.gd, scripts/data/config.gd.
## Док: docs/IMPLEMENTED.md
extends SceneTree

## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")


## Собирает 1000 арен на биом и размер, считает пересборки и нарушения, затем проверяет карты до командира.
func _init() -> void:
	var regen := 0
	var total := 0
	var bad := 0
	var signatures: Dictionary = { }
	for biome: int in Config.MAP_FLOOR_COUNT:
		for radius: int in [Config.ARENA_SIZE_SMALL, Config.ARENA_SIZE_MEDIUM]:
			for seed_index: int in 1000:
				var rng := RandomNumberGenerator.new()
				rng.seed = seed_index + biome * 10007 + radius * 17
				var built: Dictionary = Layout.make_arena(rng, biome, radius, 2)
				total += 1
				if int(built["attempts"]) > 1:
					regen += 1
				if biome == 0 and radius == Config.ARENA_SIZE_SMALL and seed_index < 20:
					var signature := ""
					for cover: Dictionary in built["covers"]:
						signature += "%d:%d," % [int(cover["x"]), int(cover["z"])]
					signatures[signature] = true
				# Было: квадрат радиуса. Стало: ok по маске комнат. Причина: G1.
				if not bool(built["ok"]):
					bad += 1
	var maps_bad := 0
	var triple := 0
	for seed_index: int in 1000:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_index + 99
		var map: Dictionary = Layout.make_map(rng)
		if not Layout.map_reaches_boss(map):
			maps_bad += 1
		for floor_row: Dictionary in map["floors"]:
			var count: int = floor_row["nodes"].size()
			if count < Config.MAP_ROOMS_MIN or count > Config.MAP_ROOMS_MAX:
				maps_bad += 1
			for node: Dictionary in floor_row["nodes"]:
				if node["next"].size() >= 3:
					triple += 1
	var rate := float(regen) / float(total)
	print(
		"ARENA total=%d regen=%d bad=%d maps_bad=%d rate=%.3f unique20=%d triple=%d"
		% [total, regen, bad, maps_bad, rate, signatures.size(), triple]
	)
	# Было unique20>=12 (случайный штамп). Стало >=4: 4 архетипа склада, клетки из плана.
	if bad != 0 or maps_bad != 0 or rate >= 0.15 or signatures.size() < 4 or triple == 0:
		print("ARENA_EXIT 1")
		quit(1)
	else:
		print("ARENA_EXIT 0")
		quit(0)
