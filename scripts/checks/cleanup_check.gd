## stalker и drone нет в каталоге, биомах и ночных флагах; мёртвые константы не живут в config.gd.
## Проверка, в игру не входит. Зовётся без окна. Читает catalog.gd, config.gd, biomes.gd.
## Док: scripts/checks/README.md.
extends SceneTree

## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")


## Ищет stalker, drone, мёртвые константы и heavy_stomp; печатает CLEANUP bad.
func _init() -> void:
	var bad := 0
	if Catalog.enemies().has(&"stalker"):
		push_error("stalker есть в каталоге")
		bad += 1
	if Catalog.nvg(&"drone") or Catalog.ir_light(&"drone"):
		push_error("NIGHT_FLAGS.drone жив")
		bad += 1
	if not Catalog.nvg(&"swarm"):
		push_error("у собак нет ПНВ")
		bad += 1
	var biomes := FileAccess.get_file_as_string("res://scripts/data/biomes.gd")
	if biomes.contains("stalker"):
		push_error("stalker в biomes.gd")
		bad += 1
	var catalog := FileAccess.get_file_as_string("res://scripts/data/catalog.gd")
	if catalog.contains("&\"drone\"") or catalog.contains("&\"stalker\""):
		push_error("drone/stalker в catalog.gd")
		bad += 1
	var cfg := FileAccess.get_file_as_string("res://scripts/data/config.gd")
	for name: String in [
		"SHIELD_BLOCK_HITS",
		"SHIELD_OPEN_TIME",
		"HEAVY_RAW_DAMAGE",
		"MEDIC_CHAIN",
		"heavy_stomp",
		"HEAVY_STOMP",
	]:
		if cfg.contains(name):
			push_error("мёртвая константа %s" % name)
			bad += 1
	if Config.ATTACKS_FOR[&"heavy"].has(&"heavy_stomp"):
		push_error("ATTACKS_FOR heavy всё ещё stomp")
		bad += 1
	print("CLEANUP bad=%d" % bad)
	if bad > 0:
		quit(1)
		return
	print("CLEANUP_EXIT 0")
	quit(0)
