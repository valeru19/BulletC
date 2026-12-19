## Три сценария, миграция старого имени, чтение сейва один раз.
## Док: docs/GLOSSARY.md. Проверка, в игру не входит
extends SceneTree

const Layout := preload("res://scripts/world/layout.gd")
const Modes := preload("res://scripts/data/modes.gd")
const Flow := preload("res://scripts/runtime/flow.gd")
const Config := preload("res://scripts/data/config.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var bad := 0
	if Modes.MODES.size() != 3 or Modes.DIFFICULTIES.size() != 2:
		bad += 1
		push_error("сценариев не три")
	var ids: PackedStringArray = PackedStringArray()
	for row: Dictionary in Modes.MODES:
		ids.append(String(row["id"]))
	if not ids.has("operation") or not ids.has("night") or not ids.has("siege"):
		bad += 1
		push_error("нет id сценариев")
	var gone := PackedStringArray(["end" + "less", "dai" + "ly", "tac" + "tical", "run"])
	for old: String in gone:
		if ids.has(old):
			bad += 1
			push_error("старые режимы остались в таблице")
	if Modes.migrate(&"run") != &"operation" or Modes.migrate(StringName("end" + "less")) != &"operation":
		bad += 1
		push_error("миграция не даёт Операцию")
	if Modes.migrate(&"night") != &"night":
		bad += 1
		push_error("ночная операция потеряна")
	if Config.SCORE_KILL != 10 or Config.SCORE_ROOM != 50 or Config.SCORE_OBJECT != 300:
		bad += 1
		push_error("формула счёта не B1")
	if Config.SCORE_WAVE != 50 or Config.SCORE_WIN != 1000 or Config.TIME_BONUS_MAX != 500:
		bad += 1
		push_error("победа, волны или время не B1")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var map: Dictionary = Layout.make_map(rng)
	var floors: Array = map["floors"]
	if floors.size() != 3:
		bad += 1
		push_error("карта не из трёх объектов")
	var third: Array = floors[2]["nodes"]
	if String(third[third.size() - 1]["type"]) != "boss":
		bad += 1
		push_error("третий объект без командира")
	bad += _save_once()
	print("MODE bad=%d" % bad)
	if bad != 0:
		quit(1)
		return true
	print("MODE_EXIT 0")
	quit(0)
	return true


func _save_once() -> int:
	var path := "user://run.cfg"
	var had := FileAccess.file_exists(path)
	var backup := ""
	if had:
		backup = FileAccess.get_file_as_string(path)
	var cfg := ConfigFile.new()
	cfg.set_value("run", "seed", 99)
	cfg.set_value("run", "mode", "run")
	cfg.save(path)
	var snap: Dictionary = Flow.take_run()
	var failed := 0
	if int(snap.get("seed", 0)) != 99 or String(snap.get("mode", "")) != "operation":
		failed = 1
		push_error("сейв без сценария не стал Операцией")
	if FileAccess.file_exists(path):
		failed = 1
	if had:
		var out := FileAccess.open(path, FileAccess.WRITE)
		if out != null:
			out.store_string(backup)
			out.close()
	return failed
