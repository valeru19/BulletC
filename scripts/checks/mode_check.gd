## Режимы: босс бесконечного этажа берётся из биома, сохранение читается один раз.
## Док: docs/DESIGN_BIBLE.md › 1. Шкала, этажи, сложность. Проверка, в игру не входит
extends SceneTree

const Layout := preload("res://scripts/world/layout.gd")
const Director := preload("res://scripts/world/director.gd")
const Modes := preload("res://scripts/data/modes.gd")
const Flow := preload("res://scripts/runtime/flow.gd")


func _init() -> void:
	var bad := 0
	if Modes.MODES.size() < 4 or Modes.DIFFICULTIES.size() < 2 or Modes.MUTATORS.size() < 5:
		bad += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var plan: Array = Director.plan(Layout.ROOM_BOSS, 5, rng)
	var last: Array = plan[plan.size() - 1]
	if String(last[0]) != "boss_2":
		bad += 1
		print("BOSS ", plan)
	var map: Dictionary = Layout.make_map(rng)
	Layout.open_endless(map)
	var floors: Array = map["floors"]
	var first: Array = floors[0]["nodes"]
	var third: Array = floors[2]["nodes"]
	if String(first[first.size() - 1]["type"]) == "boss":
		bad += 1
	if String(third[third.size() - 1]["type"]) != "boss":
		bad += 1
	Layout.grow(map, rng, 3)
	if floors.size() != 4:
		bad += 1
	bad += _save_once()
	print("MODE bad=%d" % bad)
	if bad != 0:
		quit(1)
		return
	print("MODE_EXIT 0")
	quit(0)


func _save_once() -> int:
	var path := "user://run.cfg"
	var had := FileAccess.file_exists(path)
	var backup := ""
	if had:
		backup = FileAccess.get_file_as_string(path)
	var cfg := ConfigFile.new()
	cfg.set_value("run", "seed", 99)
	cfg.set_value("run", "mode", "endless")
	cfg.save(path)
	var snap: Dictionary = Flow.take_run()
	var failed := 0
	if int(snap.get("seed", 0)) != 99 or String(snap.get("mode", "")) != "endless":
		failed = 1
	if FileAccess.file_exists(path):
		failed = 1
	if had:
		var out := FileAccess.open(path, FileAccess.WRITE)
		if out != null:
			out.store_string(backup)
			out.close()
	return failed
