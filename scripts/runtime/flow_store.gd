## Запись на диск: сейв операции, настройки, таблица результатов. Не меняет, в каком экране игрок.
## flow.gd (ход операции) наследует этот файл — один узел Flow. Файлы run.cfg, settings.cfg, records.cfg через user_files.gd.
## Док: docs/IMPLEMENTED.md › Мир и состояния; docs/CODE_GUIDE.md
extends Node

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает streams.gd.
const Streams := preload("res://scripts/runtime/streams.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает modes.gd (сценарии и сложность).
const Modes := preload("res://scripts/data/modes.gd")
## Подключает user_files.gd.
const UserFiles := preload("res://scripts/runtime/user_files.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Состояния операции.
enum State {
	MAIN_MENU,
	MAP,
	ROOM,
	CLEARED,
	PAUSED,
	RUN_END,
}


## Текущее состояние операции.
var state: int = State.MAIN_MENU
## Код операции.
var seed_value: int = 0
## Шесть генераторов от кода операции (streams.gd).
var streams: RefCounted
## Текст причины конца операции.
var reason: String = ""
## Операция завершилась победой.
var victory: bool = false
## Метка старта боя в миллисекундах. 0 — ещё не входили в помещение.
var started_msec: int = 0
## Счётчик убийств этой операции.
var kills: int = 0
## Счётчик выстрелов этой операции.
var shots: int = 0
## Счётчик попаданий пули героя.
var hits: int = 0
## Карта объектов.
var run_map: Dictionary = { }
## Номер объекта, с нуля.
var floor_index: int = 0
## Номер помещения на объекте.
var node_id: int = -1
## Сценарий: операция, ночь или осада.
var mode: StringName = &"operation"
## Второй ствол со старта. Пусто — только револьвер.
var start_gun: StringName = &""
## Старт без второго ствола: множитель счёта.
var start_solo: bool = false
## Последний посчитанный счёт операции.
var last_score: int = 0
## Сложность операции.
var difficulty: StringName = &"normal"
## Для проверки счёта: число волн осады, −1 значит взять узел siege.
var score_waves: int = -1
## Для проверки счёта: секунды операции, −1 значит время с старта.
var score_elapsed: int = -1

## Таблица разрешённых переходов state.
var _edges: Dictionary = { }
## Посещённые помещения по объекту.
var _visited: Dictionary = { }
## Зачищенные помещения по объекту.
var _done: Dictionary = { }
## Помещения, где награду уже взяли.
var _rewarded: Dictionary = { }
## Остаток рядов ящика зачистки по «объект:помещение».
var _crate_left: Dictionary = { }
## Состояние, в которое возвращает resume после паузы.
var _resume_state: int = State.ROOM


## Помечает помещение посещённым.
func _mark(target: int) -> void:
	_put(_visited, floor_index, target)


## Помечает помещение в выбранной книге: посещено, зачищено, награда взята.
func _mark_set(book: Dictionary) -> void:
	_put(book, floor_index, node_id)


## Помещение есть в этой книге.
func _has_set(book: Dictionary) -> bool:
	return book.get(floor_index, { }).has(node_id)


## Ключ ящика зачистки: объект и номер помещения.
func _crate_key() -> String:
	return "%d:%d" % [floor_index, node_id]


## Оставшиеся ряды ящика зачистки этого помещения.
func crate_rows() -> Array:
	var packed: Variant = _crate_left.get(_crate_key(), [])
	if packed is Array:
		return (packed as Array).duplicate(true)
	return []


## Пишет остаток ящика. Пустой список — ящик забран.
func set_crate_rows(rows: Array) -> void:
	var key := _crate_key()
	if rows.is_empty():
		_crate_left.erase(key)
		return
	_crate_left[key] = rows.duplicate(true)


## Стирает остаток ящика во всех помещениях (новая операция).
func _reset_crate() -> void:
	_crate_left.clear()


## Читает остаток ящика из снимка сейва.
func _load_crate(text: String) -> void:
	_crate_left = _read_crate(text)


## Пишет объект и номер помещения в книгу.
func _put(book: Dictionary, floor_key: int, room_key: int) -> void:
	if room_key < 0:
		return
	if not book.has(floor_key):
		book[floor_key] = { }
	book[floor_key][room_key] = true


## Книга в строку сейва.
func _blob(book: Dictionary) -> String:
	var parts: PackedStringArray = []
	for floor_key in book:
		var rooms: Dictionary = book[floor_key]
		for room_key in rooms:
			parts.append("%s:%s" % [floor_key, room_key])
	return ",".join(parts)


## Остаток ящика зачистки из сейва.
func _read_crate(text: String) -> Dictionary:
	if text == "":
		return { }
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return (parsed as Dictionary).duplicate(true)
	return { }


## Строка сейва в книгу.
func _read_blob(text: String) -> Dictionary:
	var book: Dictionary = { }
	if text == "":
		return book
	for piece in text.split(",", false):
		var bits: PackedStringArray = piece.split(":")
		if bits.size() != 2:
			continue
		_put(book, int(bits[0]), int(bits[1]))
	return book


## На диске есть незакрытая операция.
func has_run_file() -> bool:
	return FileAccess.file_exists(UserFiles.file("run.cfg"))


## Читает видео и звук из settings.cfg. Клавиши читает binds.gd из [input] (секция клавиш).
func load_settings() -> Dictionary:
	var data := {
		"fullscreen": true,
		"vsync": true,
		"fx": Config.FX_QUALITY_DEFAULT,
		"shake": Config.SHAKE_SCALE_DEFAULT,
		"fps": false,
		"master": 0.8,
		"sfx": 0.7,
		"ui": 0.6,
		"ui_scale": 1.0,
		"panel_alpha": 0.7,
		"hints": "auto",
	}
	var cfg := ConfigFile.new()
	if cfg.load(UserFiles.file("settings.cfg")) != OK:
		return data
	data["fullscreen"] = bool(cfg.get_value("video", "fullscreen", true))
	data["vsync"] = bool(cfg.get_value("video", "vsync", true))
	data["fx"] = int(cfg.get_value("video", "fx", Config.FX_QUALITY_DEFAULT))
	data["shake"] = float(cfg.get_value("video", "shake", Config.SHAKE_SCALE_DEFAULT))
	data["fps"] = bool(cfg.get_value("video", "fps", false))
	data["master"] = float(cfg.get_value("audio", "master", 0.8))
	data["sfx"] = float(cfg.get_value("audio", "sfx", 0.7))
	data["ui"] = float(cfg.get_value("audio", "ui", 0.6))
	return data


## Пишет видео и звук. Масштаб интерфейса пишет оболочка рядом. [input] (секция клавиш) не затирает.
func store_settings(data: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.load(UserFiles.file("settings.cfg"))
	cfg.set_value("video", "fullscreen", bool(data["fullscreen"]))
	cfg.set_value("video", "vsync", bool(data["vsync"]))
	cfg.set_value("video", "fx", int(data["fx"]))
	cfg.set_value("video", "shake", float(data["shake"]))
	cfg.set_value("video", "fps", bool(data["fps"]))
	cfg.set_value("audio", "master", float(data.get("master", 0.8)))
	cfg.set_value("audio", "sfx", float(data.get("sfx", 0.7)))
	cfg.set_value("audio", "ui", float(data.get("ui", 0.6)))
	cfg.save(UserFiles.file("settings.cfg"))


## Строки рекордов для экрана. Без поля счёта не показываются.
func load_records() -> PackedStringArray:
	var cfg := ConfigFile.new()
	if cfg.load(UserFiles.file("records.cfg")) != OK:
		return PackedStringArray()
	var lines: PackedStringArray = []
	for row: Dictionary in record_table(cfg):
		if int(row.get("score", 0)) <= 0:
			lines.append(
				"%s, %s: Нет результатов" % [String(row["name"]), String(row["diff_name"])]
			)
			continue
		lines.append(
			"%s, %s: %d, %s, %s"
			% [
				String(row["name"]),
				String(row["diff_name"]),
				int(row["score"]),
				_clock_text(int(row.get("time", 0))),
				String(row.get("progress", "")),
			]
		)
	return lines


## Часы без циклического импорта text_ru.
func _clock_text(seconds: int) -> String:
	var total := maxi(0, seconds)
	return "%d мин %02d с" % [total / 60, total % 60]


## Таблица 3 сценария × 2 сложности. Лучший счёт внутри связки.
func record_table(cfg: ConfigFile) -> Array:
	var rows: Array = []
	for scene: Dictionary in Modes.MODES:
		for diff: Dictionary in Modes.DIFFICULTIES:
			var scenario := StringName(scene["id"])
			var difficulty_id := StringName(diff["id"])
			var pack := _best_entry(cfg, scenario, difficulty_id)
			pack["name"] = String(scene["name"])
			pack["diff_name"] = String(diff["name"])
			rows.append(pack)
	return rows


## Лучшая запись связки. Старый ключ run читается как Операция.
func _best_entry(cfg: ConfigFile, scenario: StringName, difficulty_id: StringName) -> Dictionary:
	var best := {
		"mode": String(scenario),
		"difficulty": String(difficulty_id),
		"score": 0,
		"time": 0,
		"progress": "",
		"seed": 0,
		"solo": false,
	}
	for entry: Dictionary in _read_entries(cfg):
		if StringName(entry.get("mode", "")) != scenario:
			continue
		if StringName(entry.get("difficulty", "")) != difficulty_id:
			continue
		if int(entry.get("score", 0)) > int(best["score"]):
			best = entry.duplicate(true)
	if int(best["score"]) <= 0:
		var key := "%s|%s" % [String(scenario), String(difficulty_id)]
		var score := int(cfg.get_value("best", key, 0))
		if score <= 0 and scenario == &"operation":
			score = int(cfg.get_value("best", "run|%s" % String(difficulty_id), 0))
		best["score"] = score
	return best


## Читает список итогов. Старые режимы и строки без счёта отбрасывает.
func _read_entries(cfg: ConfigFile) -> Array:
	var out: Array = []
	var count := int(cfg.get_value("result", "count", 0))
	for index: int in count:
		var score := int(cfg.get_value("result", "e%d_score" % index, 0))
		if score <= 0:
			continue
		var raw := StringName(String(cfg.get_value("result", "e%d_mode" % index, "operation")))
		var scenario := Modes.migrate(raw)
		if raw != scenario and raw != &"run" and raw != &"":
			continue
		out.append(
			{
				"mode": String(scenario),
				"difficulty": String(cfg.get_value("result", "e%d_diff" % index, "normal")),
				"score": score,
				"time": int(cfg.get_value("result", "e%d_time" % index, 0)),
				"progress": String(cfg.get_value("result", "e%d_progress" % index, "")),
				"seed": int(cfg.get_value("result", "e%d_seed" % index, 0)),
				"solo": bool(cfg.get_value("result", "e%d_solo" % index, false)),
			}
		)
	return out


## Прогресс для строки результатов.
func progress_line() -> String:
	if mode == &"siege":
		var siege := get_tree().get_first_node_in_group(&"siege")
		var wave := 0
		if siege != null:
			wave = int(siege.get(&"wave"))
		if wave < 1:
			return "До первой волны"
		return "Волна %d" % wave
	return "Объект %d, помещение %d" % [floor_index + 1, maxi(node_id, 0) + 1]


## Куда возвращать операцию: бой, зачистка или карта.
func save_place() -> String:
	var at := state
	if at == State.PAUSED:
		at = _resume_state
	if at == State.ROOM:
		return "room"
	if at == State.CLEARED:
		return "cleared"
	return "map"


## Живой бой: тела, очередь пачек, место игрока, прочность ящиков.
func pack_fight() -> Dictionary:
	if save_place() != "room":
		return { }
	var waves := get_tree().get_first_node_in_group(&"waves")
	var pack: Dictionary = { }
	if waves != null and waves.has_method(&"export_fight"):
		pack = waves.call(&"export_fight")
	if pack.is_empty():
		return { }
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player != null:
		var at: Vector3 = player.global_position
		if player.has_method(&"vault_save_pos"):
			at = player.call(&"vault_save_pos")
		pack["px"] = at.x
		pack["pz"] = at.z
		pack["py"] = at.y
		pack["pr"] = player.rotation.y
	var run = null if SceneContext.current == null else SceneContext.current.room_run
	if run != null and run.get(&"fog") != null:
		pack["fog"] = run.fog.export_ids()
	var covers: Array = []
	for node in get_tree().get_nodes_in_group(&"covers"):
		covers.append(int(node.get(&"hp")))
	pack["cv"] = covers
	pack["lv"] = Config.LAYOUT_VER
	var crate_n := -1
	for node in get_tree().get_nodes_in_group(&"kit_crates"):
		crate_n = int(node.get(&"left"))
		break
	if crate_n >= 0:
		pack["bk"] = crate_n
	return pack


## Пишет текущую операцию в run.cfg.
func _write_run() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("run", "seed", seed_value)
	cfg.set_value("run", "floor", floor_index)
	cfg.set_value("run", "wave", 1)
	var player := get_tree().get_first_node_in_group(&"player")
	cfg.set_value("run", "hp", Config.PLAYER_MAX_HP if player == null else int(player.get("hp")))
	if player != null:
		cfg.set_value("run", "grenades", int(player.get("grenades")))
		cfg.set_value("run", "armor", int(player.get("armor")))
		cfg.set_value("run", "armor_heavy", player.get("armor_heavy") == true)
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null:
		cfg.set_value("run", "mag", int(weapon.get("mag")))
		cfg.set_value("run", "reserve", int(weapon.get("reserve")))
		cfg.set_value("run", "scrap", int(weapon.get("scrap")))
		cfg.set_value("run", "scale_v2", true)
		cfg.set_value("run", "mag_size", int(weapon.get("mag_size")))
		var packed: Variant = weapon.get("upgrades")
		cfg.set_value("run", "upgrades", packed if packed is Dictionary else { })
		cfg.set_value("run", "using_shotgun", false)
		cfg.set_value("run", "has_shotgun", weapon.get("has_shotgun") == true)
		cfg.set_value("run", "tube", int(weapon.get("tube")))
		cfg.set_value("run", "shotgun_reserve", int(weapon.get("shotgun_reserve")))
		cfg.set_value(
			"run",
			"slot_a",
			String(Relics.save_id(StringName(String(weapon.get("slot_a"))))),
		)
		cfg.set_value(
			"run",
			"slot_b",
			String(Relics.save_id(StringName(String(weapon.get("slot_b"))))),
		)
		cfg.set_value(
			"run",
			"slot_c",
			String(Relics.save_id(StringName(String(weapon.get("slot_c"))))),
		)
		cfg.set_value(
			"run",
			"slot_d",
			String(Relics.save_id(StringName(String(weapon.get("slot_d"))))),
		)
		cfg.set_value("run", "active_slot", int(weapon.get("active_slot")))
		cfg.set_value("run", "guns", String(weapon.call(&"guns_blob")))
		cfg.set_value("run", "fire_mode", String(weapon.get("fire_mode")))
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		var pack: Dictionary = board.call(&"export_state")
		cfg.set_value("run", "relics", String(pack.get("relics", "")))
		var gadget := String(pack.get("gadget", ""))
		if gadget != "medkit":
			gadget = ""
		cfg.set_value("run", "gadget", gadget)
		cfg.set_value("run", "armor", int(pack.get("armor", 0)))
		cfg.set_value("run", "armor_heavy", pack.get("armor_heavy", false) == true)
		cfg.set_value("run", "kits", int(pack.get("kits", 0)))
		cfg.set_value("run", "stim_floor", int(pack.get("stim_floor", -1)))
		cfg.set_value("run", "stim_crash", float(pack.get("stim_crash", 0.0)))
	cfg.set_value("run", "start_gun", String(Relics.save_id(StringName(String(start_gun)))))
	cfg.set_value("run", "start_solo", start_solo)
	cfg.set_value("run", "node", node_id)
	cfg.set_value("run", "place", save_place())
	cfg.set_value("run", "kills", kills)
	cfg.set_value("run", "shots", shots)
	cfg.set_value("run", "hits", hits)
	cfg.set_value("run", "elapsed", _elapsed_sec())
	var night := get_tree().get_first_node_in_group(&"night")
	if night != null:
		cfg.set_value("run", "battery", float(night.get(&"battery")))
		cfg.set_value("run", "lamp", bool(night.get(&"lamp_on")))
	var fight := pack_fight()
	if not fight.is_empty():
		cfg.set_value("run", "fight", JSON.stringify(fight))
	cfg.set_value("run", "visited", _blob(_visited))
	cfg.set_value("run", "done", _blob(_done))
	cfg.set_value("run", "rewarded", _blob(_rewarded))
	cfg.set_value("run", "crate_left", JSON.stringify(_crate_left))
	cfg.set_value("run", "mode", String(Modes.migrate(mode)))
	cfg.set_value("run", "difficulty", String(difficulty))
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		cfg.set_value("run", "wave", int(waves.get("wave")))
	cfg.save(UserFiles.file("run.cfg"))


## Счёт операции по правилам B1. Сложность не влияет. Множитель старта применяется в конце.
func compute_score() -> int:
	var score := kills * Config.SCORE_KILL
	if mode == &"siege":
		score += _waves_cleared() * Config.SCORE_WAVE
	else:
		score += _rooms_cleared() * Config.SCORE_ROOM
		score += _objects_cleared() * Config.SCORE_OBJECT
		score += Config.time_bonus(_elapsed_sec())
	if victory:
		score += Config.SCORE_WIN
	if start_solo:
		score = int(round(float(score) * Config.START_REVOLVER_SCORE_MULT))
	last_score = score
	return score


## Зачищенные помещения в книге _done.
func _rooms_cleared() -> int:
	var n := 0
	for floor_key: Variant in _done.keys():
		var rooms: Dictionary = _done[floor_key]
		n += rooms.size()
	return n


## Пройденные объекты: при победе все, иначе уже оставленные объекты.
func _objects_cleared() -> int:
	if victory:
		return Config.MAP_FLOOR_COUNT
	return clampi(floor_index, 0, Config.MAP_FLOOR_COUNT)


## Пережитые волны осады: победа — все; иначе пришедшие минус текущая, если в ней погибли.
func _waves_cleared() -> int:
	if score_waves >= 0:
		return score_waves
	var siege := get_tree().get_first_node_in_group(&"siege") if is_inside_tree() else null
	if siege == null:
		return 0
	var arrived := int(siege.get(&"wave"))
	var cap := int(siege.get(&"wave_max"))
	var died := false
	if not victory and is_inside_tree():
		died = not get_tree().get_nodes_in_group(&"enemies").is_empty()
	return Config.siege_scored_waves(arrived, died, victory, cap)


## Секунды операции для бонуса времени.
func _elapsed_sec() -> int:
	if score_elapsed >= 0:
		return score_elapsed
	if started_msec <= 0:
		return 0
	return int((Time.get_ticks_msec() - started_msec) / 1000.0)


## Короткая строка режима и сложности.
func rules_line() -> String:
	return "%s, %s" % [Modes.mode_name(mode), Modes.difficulty_name(difficulty)]


## Дописывает итог операции в результаты.
func _write_record() -> void:
	var elapsed := 0
	if started_msec > 0:
		elapsed = int((Time.get_ticks_msec() - started_msec) / 1000.0)
	var accuracy := 0
	if shots > 0:
		accuracy = int(round(float(hits) / float(shots) * 100.0))
	var score := compute_score()
	if score <= 0:
		return
	var scenario := Modes.migrate(mode)
	var cfg := ConfigFile.new()
	cfg.load(UserFiles.file("records.cfg"))
	var entries: Array = _read_entries(cfg)
	entries.append(
		{
			"mode": String(scenario),
			"difficulty": String(difficulty),
			"score": score,
			"time": elapsed,
			"progress": progress_line(),
			"seed": seed_value,
			"solo": start_solo,
		}
	)
	entries.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			if String(a.get("mode", "")) != String(b.get("mode", "")):
				return String(a.get("mode", "")) < String(b.get("mode", ""))
			if String(a.get("difficulty", "")) != String(b.get("difficulty", "")):
				return String(a.get("difficulty", "")) < String(b.get("difficulty", ""))
			return int(a.get("score", 0)) > int(b.get("score", 0)),
	)
	_write_entries(cfg, entries)
	var key := "%s|%s" % [String(scenario), String(difficulty)]
	var best := int(cfg.get_value("best", key, 0))
	if score > best:
		cfg.set_value("best", key, score)
	cfg.save(UserFiles.file("records.cfg"))


## Пишет список итогов.
func _write_entries(cfg: ConfigFile, entries: Array) -> void:
	cfg.set_value("result", "count", entries.size())
	for index: int in entries.size():
		var row: Dictionary = entries[index]
		cfg.set_value("result", "e%d_mode" % index, String(row.get("mode", "operation")))
		cfg.set_value("result", "e%d_diff" % index, String(row.get("difficulty", "normal")))
		cfg.set_value("result", "e%d_score" % index, int(row.get("score", 0)))
		cfg.set_value("result", "e%d_time" % index, int(row.get("time", 0)))
		cfg.set_value("result", "e%d_progress" % index, String(row.get("progress", "")))
		cfg.set_value("result", "e%d_seed" % index, int(row.get("seed", 0)))
		cfg.set_value("result", "e%d_solo" % index, bool(row.get("solo", false)))
