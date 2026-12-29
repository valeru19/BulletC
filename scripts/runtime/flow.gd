## Ход операции: меню, карта, помещение, зачистка, пауза, конец. Единственное место, которое меняет state.
## Наследует flow_store.gd (сейв, настройки, счёт). После save_and_leave сцена перезагружается; снимок живёт в pending_snapshot.
## Док: docs/IMPLEMENTED.md › Мир и состояния; docs/CODE_GUIDE.md
extends "res://scripts/runtime/flow_store.gd"

## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")

## Код операции на следующую загрузку сцены. −1 — нет заказа.
static var pending_seed: int = -1
## Снимок продолжения на следующую загрузку сцены.
static var pending_snapshot: Dictionary = { }
## Сценарий, сложность и стартовый ствол до загрузки сцены.
static var pending_rules: Dictionary = { }
## Снимок боя, который waves.restore_fight заберёт на первом входе после продолжения.
var _fight_restore: Dictionary = { }


## Встаёт в группу flow и описывает, из какого состояния куда можно перейти. Подписывается на шину.
func _ready() -> void:
	add_to_group(&"flow")
	_edges = {
		State.MAIN_MENU: [State.MAP],
		State.MAP: [State.ROOM, State.CLEARED, State.PAUSED],
		State.ROOM: [State.PAUSED, State.RUN_END, State.CLEARED, State.MAP],
		State.CLEARED: [State.ROOM, State.MAP, State.PAUSED, State.RUN_END],
		State.PAUSED: [State.ROOM, State.CLEARED, State.MAP, State.RUN_END],
		State.RUN_END: [State.MAIN_MENU],
	}
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.connect(&"enemy_killed", _on_kill)
		bus.connect(&"shot_fired", _on_shot)
		bus.connect(&"entity_hit", _on_hit)


## Этот переход разрешён таблицей рёбер.
static func accepts(current: int, next: int) -> bool:
	var edges := {
		State.MAIN_MENU: [State.MAP],
		State.MAP: [State.ROOM, State.CLEARED, State.PAUSED],
		State.ROOM: [State.PAUSED, State.RUN_END, State.CLEARED, State.MAP],
		State.CLEARED: [State.ROOM, State.MAP, State.PAUSED, State.RUN_END],
		State.PAUSED: [State.ROOM, State.CLEARED, State.MAP, State.RUN_END],
		State.RUN_END: [State.MAIN_MENU],
	}
	return edges.has(current) and (edges[current] as Array).has(next)


## Единственная запись state (текущее состояние). Никто больше state не пишет.
func change(next: int) -> bool:
	var allowed: Array = _edges.get(state, [])
	if not allowed.has(next):
		return false
	if state == State.PAUSED and next != State.RUN_END and next != _resume_state:
		return false
	if next == State.PAUSED:
		_resume_state = state
		Engine.time_scale = 1.0
	if next == State.MAIN_MENU or next == State.RUN_END:
		Engine.time_scale = 1.0
	var previous := state
	state = next
	_apply(previous)
	return true


## После сборки сцены: продолжение, новый зерно или меню.
func boot() -> void:
	get_tree().paused = false
	if not pending_snapshot.is_empty():
		var snap := pending_snapshot.duplicate(true)
		pending_snapshot = { }
		_open_run(int(snap.get("seed", 1)))
		_apply_snapshot(snap)
		floor_index = maxi(0, int(snap.get("floor", 0)))
		_settle_map()
		var fight_raw: Variant = snap.get("fight", null)
		if fight_raw is Dictionary:
			_fight_restore = (fight_raw as Dictionary).duplicate(true)
		state = State.MAIN_MENU
		change(State.MAP)
		_restore_place(String(snap.get("place", "")))
		return
	if pending_seed > 0:
		_open_run(pending_seed)
		pending_seed = -1
		_settle_map()
		state = State.MAIN_MENU
		change(State.MAP)
		if mode == &"siege":
			travel(0)
		return
	state = State.MAIN_MENU
	_apply(State.MAIN_MENU)


## Заказывает помещение с этим кодом на следующую загрузку сцены.
func request_room(requested_seed: int) -> void:
	pending_snapshot = { }
	pending_seed = Streams.resolve(requested_seed)
	get_tree().reload_current_scene()


## Сбрасывает пакет и возвращает в меню.
func request_menu() -> void:
	pending_seed = -1
	pending_snapshot = { }
	get_tree().reload_current_scene()


## Переход в помещение карты, если путь открыт.
func travel(target: int) -> bool:
	if not can_travel(target):
		return false
	node_id = target
	_mark(target)
	return change(State.ROOM)


## В это помещение можно войти: оно связано с уже пройденными.
## Незачищенное текущее можно войти снова. Следующее закрыто, пока текущее не зачищено.
func can_travel(target: int) -> bool:
	var nodes := _nodes()
	if target < 0 or target >= nodes.size():
		return false
	if node_id < 0:
		return target == 0
	var done_here := _room_in(_done, node_id)
	if target == node_id:
		return not done_here
	if not done_here:
		return false
	var nxt: Array = nodes[node_id]["next"]
	return nxt.has(target)


## Из зачистки на карту объекта.
func leave_to_map() -> bool:
	return change(State.MAP)


## С карты обратно в текущее помещение: бой, если не зачищено, иначе зачистка с дверями.
func back_to_cleared() -> bool:
	if node_id < 0:
		return false
	if not room_done():
		return change(State.ROOM)
	if not change(State.CLEARED):
		return false
	_rebuild_cleared()
	return true


## Снимает паузу и возвращает предыдущее состояние.
func resume() -> bool:
	return change(_resume_state)


## Бой кончился: помечает помещение зачищенным и переходит в CLEARED (зачистка).
func on_room_cleared() -> void:
	if state != State.ROOM:
		return
	if current_node().is_empty():
		return
	_mark_set(_done)
	change(State.CLEARED)


## Это помещение уже было зачищено в этой операции.
func room_done() -> bool:
	return _has_set(_done)


## Награда помещения уже взята.
func reward_taken() -> bool:
	return _has_set(_rewarded)


## Помечает, что награду взяли.
func mark_reward() -> void:
	_mark_set(_rewarded)
	set_crate_rows([])


## Командир объекта убит: следующий объект или конец операции.
func finish_floor() -> bool:
	if state != State.CLEARED:
		return false
	var row := current_node()
	if row.is_empty():
		return false
	var is_boss := StringName(row["type"]) == Layout.ROOM_BOSS
	if not is_boss:
		return false
	if floor_index >= Config.MAP_FLOOR_COUNT - 1:
		victory = true
		reason = "Операция выполнена"
		return change(State.RUN_END)
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null and board.has_method(&"stim_leave_floor"):
		board.call(&"stim_leave_floor")
	floor_index += 1
	node_id = -1
	return change(State.MAP)


## На этом объекте стоит снабженец. Пункт снабжения есть на каждом объекте.
func merchant_here() -> bool:
	return true


## Это последний объект со снабженцем.
func last_merchant_floor() -> bool:
	return floor_index + 1 >= Config.MAP_FLOOR_COUNT


## Сейчас помещение зачистки.
func fighting() -> bool:
	return state == State.ROOM


## Магнит Q доступен после зачистки помещения.
func magnet_open() -> bool:
	return state == State.CLEARED


## Это помещение уже посещали.
func seen(target: int) -> bool:
	return _visited.get(floor_index, { }).has(target)


## Текущее помещение карты.
func current_node() -> Dictionary:
	return node_at(node_id)


## Помещение текущего объекта по номеру.
func node_at(target: int) -> Dictionary:
	var nodes := _nodes()
	if target < 0 or target >= nodes.size():
		return { }
	return nodes[target]


## Имя объекта на карте.
func floor_title() -> String:
	var floors: Array = run_map.get("floors", [])
	if floor_index < 0 or floor_index >= floors.size():
		return "Объект"
	return "Объект %d. %s" % [floor_index + 1, floors[floor_index]["name"]]


## Номер биома текущего объекта.
func current_biome() -> int:
	var floors: Array = run_map.get("floors", [])
	if floor_index < 0 or floor_index >= floors.size():
		return 0
	return int(floors[floor_index]["biome"])


## Создаёт карту и потоки от зерна и входит на карту.
func _open_run(seed: int) -> void:
	seed_value = seed
	streams = Streams.new()
	streams.open(seed_value)
	run_map = Layout.make_map(streams.map)
	_adopt_rules()
	floor_index = 0
	node_id = -1
	_visited.clear()
	_done.clear()
	_rewarded.clear()
	_reset_crate()
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		board.call(&"reset_run")
		board.call(&"prepare_kits", streams.loot)
	var night := get_tree().get_first_node_in_group(&"night")
	if night != null:
		night.call(&"begin")


## Помещения текущего объекта.
func _nodes() -> Array:
	var floors: Array = run_map.get("floors", [])
	if floor_index < 0 or floor_index >= floors.size():
		return []
	return floors[floor_index]["nodes"]


## Пишет сейв и перезагружает сцену в меню.
func save_and_leave() -> void:
	_write_run()
	pending_seed = -1
	pending_snapshot = { }
	get_tree().reload_current_scene()


## После чтения сейва: осада в бой, иначе место паузы.
func _restore_place(place: String) -> void:
	if mode == &"siege":
		travel(0)
		return
	if place == "":
		place = "map" if node_id < 0 or room_done() else "room"
	if place == "room" and node_id >= 0:
		change(State.ROOM)
		return
	if place == "cleared" and node_id >= 0:
		if change(State.CLEARED):
			_rebuild_cleared()


## Входит в зачищенное помещение и открывает двери.
func _rebuild_cleared() -> void:
	var run = null if SceneContext.current == null else SceneContext.current.room_run
	if run != null:
		run.enter_room()
	var doors = null if SceneContext.current == null else SceneContext.current.portals
	if doors != null:
		doors.open_doors()


## Помещение есть в книге текущего объекта.
func _room_in(book: Dictionary, room: int) -> bool:
	return book.get(floor_index, { }).has(room)


## Снимок боя на первый вход в помещение после продолжения.
func take_fight() -> Dictionary:
	var pack := _fight_restore.duplicate(true)
	_fight_restore = { }
	if pack.is_empty():
		return pack
	if int(pack.get("lv", 0)) != Config.LAYOUT_VER:
		return { }
	return pack


## Читает сейв и перезагружает сцену уже в операции.
func continue_run() -> bool:
	var snap := take_run()
	if snap.is_empty():
		return false
	pending_seed = -1
	pending_snapshot = snap
	get_tree().reload_current_scene()
	return true


## После смены состояния: пауза дерева, вход в помещение, карта, конец.
func _apply(previous: int) -> void:
	var host = null if SceneContext.current == null else SceneContext.current.host
	var playing := state == State.ROOM or state == State.CLEARED
	if host != null:
		host.set_playing(playing)
	get_tree().paused = state == State.PAUSED or state == State.RUN_END
	if state == State.ROOM and previous != State.PAUSED:
		if started_msec == 0:
			started_msec = Time.get_ticks_msec()
			kills = 0
			shots = 0
			hits = 0
		var run = null if SceneContext.current == null else SceneContext.current.room_run
		if run != null:
			run.enter_room()
	elif state == State.CLEARED and previous == State.ROOM:
		var doors = null if SceneContext.current == null else SceneContext.current.portals
		if doors != null:
			doors.open_doors()
	elif state == State.MAP and previous != State.PAUSED:
		if host != null:
			host.present_map()
	elif state == State.RUN_END:
		Engine.time_scale = 1.0
		UserFiles.erase("run.cfg")
		_write_record()
	var shell := get_tree().get_first_node_in_group(&"shell")
	if shell != null:
		shell.call("refresh")


## Раскладывает сейв по игроку, стволу, волнам и набору.
func _apply_snapshot(snap: Dictionary) -> void:
	var player := get_tree().get_first_node_in_group(&"player")
	if player != null:
		player.set("hp", int(snap.get("hp", Config.PLAYER_MAX_HP)))
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null:
		weapon.call("apply_run", snap)
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.call("apply_run", snap)
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		board.call(&"import_state", snap)
	if player != null and snap.has("grenades"):
		player.set("grenades", int(snap.get("grenades", Config.START_GRENADES)))
	kills = int(snap.get("kills", 0))
	shots = int(snap.get("shots", 0))
	hits = int(snap.get("hits", 0))
	var elapsed := int(snap.get("elapsed", 0))
	if elapsed > 0:
		started_msec = Time.get_ticks_msec() - elapsed * 1000
	var night := get_tree().get_first_node_in_group(&"night")
	if night != null:
		if snap.has("battery"):
			night.set(&"battery", float(snap.get("battery", Config.FLASHLIGHT_BATTERY)))
		if snap.has("lamp"):
			night.set(&"lamp_on", bool(snap.get("lamp", true)))
	mode = Modes.migrate(StringName(String(snap.get("mode", "operation"))))
	difficulty = StringName(String(snap.get("difficulty", "normal")))
	start_gun = StringName(String(snap.get("start_gun", "")))
	start_solo = bool(snap.get("start_solo", false))
	node_id = int(snap.get("node", -1))
	_visited = _read_blob(String(snap.get("visited", "")))
	_done = _read_blob(String(snap.get("done", "")))
	_rewarded = _read_blob(String(snap.get("rewarded", "")))
	_load_crate(String(snap.get("crate_left", "")))


## Читает run.cfg и сразу удаляет файл, чтобы продолжение не повторилось само.
static func take_run() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(UserFiles.file("run.cfg")) != OK:
		return { }
	var seed_found := int(cfg.get_value("run", "seed", 0))
	if seed_found <= 0:
		return { }
	var snap := {
		"seed": seed_found,
		"floor": int(cfg.get_value("run", "floor", 0)),
		"wave": int(cfg.get_value("run", "wave", 1)),
		"hp": int(cfg.get_value("run", "hp", 100)),
		"mag": int(cfg.get_value("run", "mag", 6)),
		"reserve": int(cfg.get_value("run", "reserve", 12)),
		"scale_v2": bool(cfg.get_value("run", "scale_v2", false)),
		"mag_size": int(cfg.get_value("run", "mag_size", 6)),
		"upgrades": { },
		"using_shotgun": bool(cfg.get_value("run", "using_shotgun", false)),
		"has_shotgun": bool(cfg.get_value("run", "has_shotgun", false)),
		"tube": int(cfg.get_value("run", "tube", 0)),
		"shotgun_reserve": int(cfg.get_value("run", "shotgun_reserve", 0)),
		"relics": String(cfg.get_value("run", "relics", "")),
		"gadget": String(cfg.get_value("run", "gadget", "")),
		"kits": int(cfg.get_value("run", "kits", 0)),
		"kit": bool(cfg.get_value("run", "kit", true)),
		"armor": int(cfg.get_value("run", "armor", 0)),
		"armor_heavy": bool(cfg.get_value("run", "armor_heavy", false)),
		"stim_floor": int(cfg.get_value("run", "stim_floor", -1)),
		"stim_crash": float(cfg.get_value("run", "stim_crash", 0.0)),
		"mode": String(
			Modes.migrate(StringName(String(cfg.get_value("run", "mode", "operation"))))
		),
		"difficulty": String(cfg.get_value("run", "difficulty", "normal")),
		"node": int(cfg.get_value("run", "node", -1)),
		"place": String(cfg.get_value("run", "place", "")),
		"visited": String(cfg.get_value("run", "visited", "")),
		"done": String(cfg.get_value("run", "done", "")),
		"rewarded": String(cfg.get_value("run", "rewarded", "")),
		"crate_left": String(cfg.get_value("run", "crate_left", "")),
		"kills": int(cfg.get_value("run", "kills", 0)),
		"shots": int(cfg.get_value("run", "shots", 0)),
		"hits": int(cfg.get_value("run", "hits", 0)),
		"elapsed": int(cfg.get_value("run", "elapsed", 0)),
	}
	var packed: Variant = cfg.get_value("run", "upgrades", { })
	if packed is Dictionary:
		snap["upgrades"] = (packed as Dictionary).duplicate(true)
	if cfg.has_section_key("run", "scrap"):
		snap["scrap"] = int(cfg.get_value("run", "scrap", 0))
	if cfg.has_section_key("run", "slot_a"):
		snap["slot_a"] = String(cfg.get_value("run", "slot_a", ""))
		snap["slot_b"] = String(cfg.get_value("run", "slot_b", ""))
		snap["slot_c"] = String(cfg.get_value("run", "slot_c", ""))
		snap["slot_d"] = String(cfg.get_value("run", "slot_d", ""))
		snap["active_slot"] = int(cfg.get_value("run", "active_slot", 0))
		snap["guns"] = String(cfg.get_value("run", "guns", ""))
	if cfg.has_section_key("run", "fire_mode"):
		snap["fire_mode"] = String(cfg.get_value("run", "fire_mode", "auto"))
	if cfg.has_section_key("run", "start_gun"):
		snap["start_gun"] = String(cfg.get_value("run", "start_gun", ""))
	if cfg.has_section_key("run", "start_solo"):
		snap["start_solo"] = bool(cfg.get_value("run", "start_solo", false))
	if cfg.has_section_key("run", "grenades"):
		snap["grenades"] = int(cfg.get_value("run", "grenades", Config.START_GRENADES))
	if cfg.has_section_key("run", "battery"):
		snap["battery"] = float(cfg.get_value("run", "battery", Config.FLASHLIGHT_BATTERY))
	if cfg.has_section_key("run", "lamp"):
		snap["lamp"] = bool(cfg.get_value("run", "lamp", true))
	if cfg.has_section_key("run", "fight"):
		var raw: Variant = JSON.parse_string(String(cfg.get_value("run", "fight", "")))
		if raw is Dictionary:
			snap["fight"] = (raw as Dictionary).duplicate(true)
	UserFiles.erase("run.cfg")
	return snap


## Запоминает режим, сложность и стартовый ствол до загрузки сцены.
func arm_rules(data: Dictionary) -> void:
	pending_rules = data.duplicate(true)


## Множитель здоровья рядовых по объекту и сложности.
func hp_mult() -> float:
	return _floor_factor(Config.FLOOR_HP) * hard_hp_mult()


## Множитель здоровья вида. Ветеран первого объекта слабее карточки.
func hp_mult_for(kind: String) -> float:
	if kind.begins_with("boss") or kind.begins_with("mini"):
		return hard_hp_mult()
	if kind == "swarm":
		return 1.0
	if (kind == "elite" or kind == "officer") and floor_index <= 0:
		return float(Config.ELITE_FLOOR1_HP) / float(maxi(1, Config.ELITE_HP)) * hard_hp_mult()
	return hp_mult()


## Множитель тяжёлой сложности для здоровья.
func hard_hp_mult() -> float:
	return Config.HARD_HP if difficulty == &"hard" else 1.0


## Множитель урона противника по объекту.
func damage_mult() -> float:
	return _floor_factor(Config.FLOOR_DAMAGE) * hard_damage_mult()


## Множитель тяжёлой сложности для урона.
func hard_damage_mult() -> float:
	return Config.HARD_DAMAGE if difficulty == &"hard" else 1.0


## Берёт множитель из таблицы объекта.
func _floor_factor(table: Array) -> float:
	if table.is_empty():
		return 1.0
	var index := clampi(floor_index, 0, table.size() - 1)
	return float(table[index])


## Цена пункта снабжения. На повышенной сложности умножает на HARD_PRICE и округляет вверх.
func priced(base: int) -> int:
	if base <= 0 or difficulty != &"hard":
		return base
	return maxi(1, int(ceil(float(base) * Config.HARD_PRICE)))


## Держит индекс объекта внутри карты.
func _settle_map() -> void:
	var count := (run_map.get("floors", []) as Array).size()
	floor_index = clampi(floor_index, 0, maxi(0, count - 1))


## Применяет пакет правил после загрузки сцены.
func _adopt_rules() -> void:
	if pending_rules.is_empty():
		mode = &"operation"
		difficulty = &"normal"
		start_gun = &""
		start_solo = true
		return
	mode = Modes.migrate(StringName(String(pending_rules.get("mode", "operation"))))
	difficulty = StringName(String(pending_rules.get("difficulty", "normal")))
	start_gun = StringName(String(pending_rules.get("start_gun", "")))
	start_solo = start_gun == &""
	pending_rules = { }


## Строка итога операции.
func summary() -> String:
	var elapsed := 0
	if started_msec > 0:
		elapsed = int((Time.get_ticks_msec() - started_msec) / 1000.0)
	var accuracy := 0
	if shots > 0:
		accuracy = int(round(float(hits) / float(shots) * 100.0))
	return "Объект: %d из 3\nУничтожено: %d\nВремя: %s\nТочность: %d%%\nКод операции: %d" % [
		floor_index + 1,
		kills,
		Text.clock(elapsed),
		accuracy,
		seed_value,
	]


## Подпись текущего помещения.
func _room_text() -> String:
	var row := current_node()
	if row.is_empty():
		return "карта"
	return Layout.room_title(StringName(row["type"]), false)


## Счётчик убийств.
func _on_kill(_kind: StringName, _place: Vector3, _by_ap: bool) -> void:
	kills += 1


## Счётчик выстрелов.
func _on_shot(_is_ap: bool, _place: Vector3, _direction: Vector3) -> void:
	shots += 1


## Счётчик попаданий, если источник — игрок.
func _on_hit(_victim: StringName, source: StringName, _place: Vector3, _damage: int) -> void:
	if source == &"player_bullet":
		hits += 1
