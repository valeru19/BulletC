## Запись забега, настроек и рекордов в user://.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends Node

## Единственная запись состояния забега. В комнату пускает только карта.
## Сид переживает одну перезагрузку сцены статическим пакетом, это не автозагрузка.

const Config := preload("res://scripts/data/config.gd")
const Streams := preload("res://scripts/runtime/streams.gd")
const Layout := preload("res://scripts/world/layout.gd")
const Modes := preload("res://scripts/data/modes.gd")

## Состояния забега. REWARD оставлен, чтобы номера дальше не сдвинулись.
enum State { MAIN_MENU, MAP, ROOM, CLEARED, REWARD, PAUSED, RUN_END }


## Текущее состояние забега.
var state: int = State.MAIN_MENU
## Сид забега.
var seed_value: int = 0
var streams: RefCounted
var reason: String = ""
var victory: bool = false
var started_msec: int = 0
var kills: int = 0
var shots: int = 0
var hits: int = 0
## Карта этажей.
var run_map: Dictionary = {}
## Номер этажа, с нуля.
var floor_index: int = 0
## Номер комнаты на этаже.
var node_id: int = -1
var mode: StringName = &"run"
var start_gun: StringName = &"revolver"
var difficulty: StringName = &"normal"
var mutators: Array[StringName] = []

var _edges: Dictionary = {}
var _visited: Dictionary = {}
var _done: Dictionary = {}
var _rewarded: Dictionary = {}
var _resume_state: int = State.ROOM

## Помечает комнату посещённой.
func _mark(target: int) -> void:
	_put(_visited, floor_index, target)

## Помечает комнату в выбранной книге: посещена, зачищена, награда взята.
func _mark_set(book: Dictionary) -> void:
	_put(book, floor_index, node_id)

## Комната есть в этой книге.
func _has_set(book: Dictionary) -> bool:
	return book.get(floor_index, {}).has(node_id)

## Пишет этаж и номер комнаты в книгу.
func _put(book: Dictionary, floor_key: int, room_key: int) -> void:
	if room_key < 0:
		return
	if not book.has(floor_key):
		book[floor_key] = {}
	book[floor_key][room_key] = true

## Книга в строку сейва.
func _blob(book: Dictionary) -> String:
	var parts: PackedStringArray = []
	for floor_key in book:
		var rooms: Dictionary = book[floor_key]
		for room_key in rooms:
			parts.append("%s:%s" % [floor_key, room_key])
	return ",".join(parts)

## Строка сейва в книгу.
func _read_blob(text: String) -> Dictionary:
	var book: Dictionary = {}
	if text == "":
		return book
	for piece in text.split(",", false):
		var bits: PackedStringArray = piece.split(":")
		if bits.size() != 2:
			continue
		_put(book, int(bits[0]), int(bits[1]))
	return book

## На диске есть незакрытый забег.
func has_run_file() -> bool:
	return FileAccess.file_exists("user://run.cfg")

## Читает видео и звук из user://settings.cfg.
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
		"weapon_side": "right",
		"panel_alpha": 0.7,
		"hints": "auto",
	}
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") != OK:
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

## Пишет видео и звук. Масштаб интерфейса пишет оболочка рядом.
func store_settings(data: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "fullscreen", bool(data["fullscreen"]))
	cfg.set_value("video", "vsync", bool(data["vsync"]))
	cfg.set_value("video", "fx", int(data["fx"]))
	cfg.set_value("video", "shake", float(data["shake"]))
	cfg.set_value("video", "fps", bool(data["fps"]))
	cfg.set_value("audio", "master", float(data.get("master", 0.8)))
	cfg.set_value("audio", "sfx", float(data.get("sfx", 0.7)))
	cfg.set_value("audio", "ui", float(data.get("ui", 0.6)))
	cfg.save("user://settings.cfg")

## Строки рекордов для экрана. Времени и даты в файле нет.
func load_records() -> PackedStringArray:
	var cfg := ConfigFile.new()
	if cfg.load("user://records.cfg") != OK:
		return PackedStringArray()
	var lines: PackedStringArray = []
	for row: Dictionary in Modes.MODES:
		for diff: Dictionary in Modes.DIFFICULTIES:
			var key := "%s|%s" % [String(row["id"]), String(diff["id"])]
			var best := int(cfg.get_value("best", key, 0))
			if best > 0:
				lines.append("%s, %s: %d" % [String(row["name"]), String(diff["name"]), best])
	var day := int(Time.get_unix_time_from_system() / 86400)
	var daily := int(cfg.get_value("best", "daily|%d" % day, 0))
	if daily > 0:
		lines.append("Сегодня: %d" % daily)
	for index: int in 8:
		var line: String = str(cfg.get_value("board", "line%d" % index, ""))
		if line != "":
			lines.append(line)
	return lines

## Пишет текущий забег в user://run.cfg.
func _write_run() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("run", "seed", seed_value)
	cfg.set_value("run", "floor", floor_index)
	cfg.set_value("run", "wave", 1)
	cfg.set_value("run", "shopping", false)
	var player := get_tree().get_first_node_in_group(&"player")
	cfg.set_value("run", "hp", Config.PLAYER_MAX_HP if player == null else int(player.get("hp")))
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null:
		cfg.set_value("run", "mag", int(weapon.get("mag")))
		cfg.set_value("run", "reserve", int(weapon.get("reserve")))
		cfg.set_value("run", "scrap", int(weapon.get("scrap")))
		cfg.set_value("run", "scale_v2", true)
		cfg.set_value("run", "mag_size", int(weapon.get("mag_size")))
		cfg.set_value("run", "reload_level", int(weapon.get("reload_level")))
		cfg.set_value("run", "mag_level", int(weapon.get("mag_level")))
		cfg.set_value("run", "spread_level", int(weapon.get("spread_level")))
		cfg.set_value("run", "pierce_bonus", int(weapon.get("pierce_bonus")))
		cfg.set_value("run", "ricochet_bonus", int(weapon.get("ricochet_bonus")))
		cfg.set_value("run", "reload_move_level", int(weapon.get("reload_move_level")))
		cfg.set_value("run", "using_shotgun", bool(weapon.get("using_shotgun")))
		cfg.set_value("run", "has_shotgun", bool(weapon.get("has_shotgun")))
		cfg.set_value("run", "tube", int(weapon.get("tube")))
		cfg.set_value("run", "shotgun_reserve", int(weapon.get("shotgun_reserve")))
		cfg.set_value("run", "slot_a", String(weapon.get("slot_a")))
		cfg.set_value("run", "slot_b", String(weapon.get("slot_b")))
		cfg.set_value("run", "active_slot", int(weapon.get("active_slot")))
		cfg.set_value("run", "guns", String(weapon.call(&"guns_blob")))
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		var pack: Dictionary = board.call(&"export_state")
		cfg.set_value("run", "relics", String(pack.get("relics", "")))
		cfg.set_value("run", "gadget", String(pack.get("gadget", "")))
		cfg.set_value("run", "kit", bool(pack.get("kit", false)))
		cfg.set_value("run", "plates", int(pack.get("plates", 0)))
	cfg.set_value("run", "node", node_id)
	cfg.set_value("run", "visited", _blob(_visited))
	cfg.set_value("run", "done", _blob(_done))
	cfg.set_value("run", "rewarded", _blob(_rewarded))
	cfg.set_value("run", "mode", String(mode))
	cfg.set_value("run", "difficulty", String(difficulty))
	var marks: PackedStringArray = []
	for id: StringName in mutators:
		marks.append(String(id))
	cfg.set_value("run", "mutators", ",".join(marks))
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		cfg.set_value("run", "wave", int(waves.get("wave")))
		cfg.set_value("run", "shopping", bool(waves.get("shopping")))
		cfg.set_value("run", "cover_level", int(waves.get("cover_level")))
		cfg.set_value("run", "cover_bonus", int(waves.get("cover_bonus")))
		cfg.set_value("run", "barrel_level", int(waves.get("barrel_level")))
	cfg.save("user://run.cfg")

## Короткая строка режима и сложности.
func rules_line() -> String:
	var text := "%s, %s" % [Modes.mode_name(mode), Modes.difficulty_name(difficulty)]
	for id: StringName in mutators:
		for row: Dictionary in Modes.MUTATORS:
			if row["id"] == id:
				text += ", %s" % String(row["name"])
	return text

## Дописывает итог забега в рекорды.
func _write_record() -> void:
	var elapsed := 0
	if started_msec > 0:
		elapsed = int((Time.get_ticks_msec() - started_msec) / 1000.0)
	var accuracy := 0
	if shots > 0:
		accuracy = int(round(float(hits) / float(shots) * 100.0))
	var title := "Победа" if victory else "Поражение"
	var score := kills * Config.SCORE_KILL + (floor_index + 1) * Config.SCORE_FLOOR
	if victory:
		score += Config.SCORE_WIN
	for id: StringName in mutators:
		score += Modes.mutator_bonus(id)
	var line := "%s  %s  этаж %d  очки %d  убийства %d  сид %d" % [
		title, rules_line(), floor_index + 1, score, kills, seed_value
	]
	var cfg := ConfigFile.new()
	cfg.load("user://records.cfg")
	var recent: PackedStringArray = [line]
	for index: int in 8:
		var old := String(cfg.get_value("board", "line%d" % index, ""))
		if old != "" and recent.size() < 8:
			recent.append(old)
	for index: int in recent.size():
		cfg.set_value("board", "line%d" % index, recent[index])
	var key := "%s|%s" % [String(mode), String(difficulty)]
	var best := int(cfg.get_value("best", key, 0))
	if score > best:
		cfg.set_value("best", key, score)
	if mode == &"daily":
		var day := int(Time.get_unix_time_from_system() / 86400)
		var daily_key := "daily|%d" % day
		var daily_best := int(cfg.get_value("best", daily_key, 0))
		if score > daily_best:
			cfg.set_value("best", daily_key, score)
	cfg.save("user://records.cfg")
