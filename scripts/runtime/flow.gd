## Состояния забега: меню, карта, комната, зачистка, пауза, конец.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends "res://scripts/runtime/flow_store.gd"

static var pending_seed: int = -1
static var pending_snapshot: Dictionary = {}
static var pending_rules: Dictionary = {}

## Встаёт в группу flow и описывает, из какого состояния куда можно перейти.
func _ready() -> void:
	add_to_group(&"flow")
	_edges = {
		State.MAIN_MENU: [State.MAP],
		State.MAP: [State.ROOM, State.CLEARED, State.PAUSED],
		State.ROOM: [State.PAUSED, State.RUN_END, State.CLEARED, State.MAP],
		State.CLEARED: [State.ROOM, State.MAP, State.PAUSED, State.RUN_END],
		State.PAUSED: [State.ROOM, State.CLEARED, State.MAP, State.RUN_END],
		State.RUN_END: [State.MAIN_MENU],
		# Reserved. Nothing transitions here. Kept so later enum values stay stable.
		State.REWARD: [],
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

## Единственная запись состояния. Никто больше state не пишет.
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

## После сборки сцены: продолжение, новый сид или меню.
func boot() -> void:
	get_tree().paused = false
	if not pending_snapshot.is_empty():
		var snap := pending_snapshot.duplicate(true)
		pending_snapshot = {}
		_open_run(int(snap.get("seed", 1)))
		_apply_snapshot(snap)
		floor_index = maxi(0, int(snap.get("floor", 0)))
		_settle_map()
		state = State.MAIN_MENU
		change(State.MAP)
		return
	if pending_seed > 0:
		_open_run(pending_seed)
		pending_seed = -1
		_settle_map()
		state = State.MAIN_MENU
		change(State.MAP)
		return
	state = State.MAIN_MENU
	_apply(State.MAIN_MENU)

## Заказывает комнату с этим сидом на следующую загрузку сцены.
func request_room(requested_seed: int) -> void:
	pending_snapshot = {}
	pending_seed = Streams.resolve(requested_seed)
	get_tree().reload_current_scene()

## Заказывает ежедневный забег.
func request_daily() -> void:
	request_room(Streams.daily_seed())

## Сбрасывает пакет и возвращает в меню.
func request_menu() -> void:
	pending_seed = -1
	pending_snapshot = {}
	get_tree().reload_current_scene()

## Переход в комнату карты, если путь открыт.
func travel(target: int) -> bool:
	if not can_travel(target):
		return false
	node_id = target
	_mark(target)
	return change(State.ROOM)

## В эту комнату можно войти: она связана с уже пройденными.
func can_travel(target: int) -> bool:
	var nodes := _nodes()
	if target < 0 or target >= nodes.size():
		return false
	if node_id < 0:
		return target == 0
	var nxt: Array = nodes[node_id]["next"]
	return nxt.has(target)

## Из зачистки на карту этажа.
func leave_to_map() -> bool:
	return change(State.MAP)

## С карты обратно в зачищенную комнату.
func back_to_cleared() -> bool:
	if node_id < 0:
		return false
	return change(State.CLEARED)

## Снимает паузу и возвращает предыдущее состояние.
func resume() -> bool:
	return change(_resume_state)

## Бой кончился, состояние CLEARED.
func on_room_cleared() -> void:
	if state != State.ROOM:
		return
	if current_node().is_empty():
		return
	_mark_set(_done)
	change(State.CLEARED)

## Эта комната уже была зачищена в этом забеге.
func room_done() -> bool:
	return _has_set(_done)

## Награда комнаты уже взята.
func reward_taken() -> bool:
	return _has_set(_rewarded)

## Помечает, что награду взяли.
func mark_reward() -> void:
	_mark_set(_rewarded)

## Босс этажа убит: следующий этаж или конец забега.
func finish_floor() -> bool:
	if state != State.CLEARED:
		return false
	var row := current_node()
	if row.is_empty():
		return false
	var is_boss := StringName(row["type"]) == Layout.ROOM_BOSS
	var is_exit := (row["next"] as Array).is_empty()
	var endless := mode == &"endless"
	if not is_boss and not (endless and is_exit):
		return false
	if endless:
		var floors: Array = run_map.get("floors", [])
		if floor_index >= floors.size() - 1 and streams != null:
			Layout.grow(run_map, streams.map, floor_index + 1)
		floor_index += 1
		node_id = -1
		return change(State.MAP)
	if floor_index >= Config.MAP_FLOOR_COUNT - 1:
		victory = true
		reason = "Босс последнего этажа пал"
		return change(State.RUN_END)
	floor_index += 1
	node_id = -1
	return change(State.MAP)

## На этом этаже стоит торговец.
func merchant_here() -> bool:
	return floor_index + 1 <= Config.SHOP_LAST_FLOOR

## Это последний этаж с торговцем.
func last_merchant_floor() -> bool:
	return floor_index + 1 == Config.SHOP_LAST_FLOOR

## Сейчас комната боя.
func fighting() -> bool:
	return state == State.ROOM

## Магнит Q уже открыт реликвией.
func magnet_open() -> bool:
	return state == State.CLEARED

## Эту комнату уже посещали.
func seen(target: int) -> bool:
	return _visited.get(floor_index, {}).has(target)

## Текущая комната карты.
func current_node() -> Dictionary:
	return node_at(node_id)

## Комната по номеру.
func node_at(target: int) -> Dictionary:
	var nodes := _nodes()
	if target < 0 or target >= nodes.size():
		return {}
	return nodes[target]

## Имя этажа на карте.
func floor_title() -> String:
	var floors: Array = run_map.get("floors", [])
	if floor_index < 0 or floor_index >= floors.size():
		return "Этаж"
	return "%s, этаж %d" % [floors[floor_index]["name"], floor_index + 1]

## Номер этажа 0, 1 или 2.
func current_biome() -> int:
	var floors: Array = run_map.get("floors", [])
	if floor_index < 0 or floor_index >= floors.size():
		return 0
	return int(floors[floor_index]["biome"])

## Создаёт карту и потоки от сида и входит на карту.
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
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		board.call(&"reset_run")
		board.call(&"prepare_kits", streams.loot)

## Комнаты текущего этажа.
func _nodes() -> Array:
	var floors: Array = run_map.get("floors", [])
	if floor_index < 0 or floor_index >= floors.size():
		return []
	return floors[floor_index]["nodes"]

## Пишет сейв и перезагружает сцену в меню.
func save_and_leave() -> void:
	_write_run()
	pending_seed = -1
	pending_snapshot = {}
	get_tree().reload_current_scene()

## Читает сейв и перезагружает сцену уже в забеге.
func continue_run() -> bool:
	var snap := take_run()
	if snap.is_empty():
		return false
	pending_seed = -1
	pending_snapshot = snap
	get_tree().reload_current_scene()
	return true

## После смены состояния: пауза дерева, вход в комнату, карта, конец.
func _apply(previous: int) -> void:
	var scene := get_tree().current_scene
	var playing := state == State.ROOM or state == State.CLEARED
	if scene != null and scene.has_method(&"set_playing"):
		scene.call("set_playing", playing)
	get_tree().paused = state == State.PAUSED or state == State.RUN_END
	if state == State.MAIN_MENU or state == State.RUN_END:
		var shop := get_tree().get_first_node_in_group(&"shop")
		if shop != null:
			shop.call("close_shop")
	if state == State.ROOM and previous != State.PAUSED:
		if started_msec == 0:
			started_msec = Time.get_ticks_msec()
			kills = 0
			shots = 0
			hits = 0
		if scene != null:
			scene.call(&"enter_room")
	elif state == State.CLEARED and previous == State.ROOM:
		if scene != null:
			scene.call(&"open_doors")
	elif state == State.MAP and previous != State.PAUSED:
		if scene != null:
			scene.call(&"present_map")
	elif state == State.RUN_END:
		Engine.time_scale = 1.0
		var folder := DirAccess.open("user://")
		if folder != null and folder.file_exists("run.cfg"):
			folder.remove("run.cfg")
		_write_record()
	var shell := get_tree().get_first_node_in_group(&"shell")
	if shell != null:
		shell.call("refresh")

## Передаёт волнам генератор событий и номер пачки.
func _arm_waves(shopping: bool, wave_index: int) -> void:
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves == null or streams == null:
		return
	waves.call("arm", streams.event, wave_index, shopping)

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
	mode = StringName(String(snap.get("mode", "run")))
	difficulty = StringName(String(snap.get("difficulty", "normal")))
	_set_mutators(String(snap.get("mutators", "")))
	node_id = int(snap.get("node", -1))
	_visited = _read_blob(String(snap.get("visited", "")))
	_done = _read_blob(String(snap.get("done", "")))
	_rewarded = _read_blob(String(snap.get("rewarded", "")))

## Читает user://run.cfg и сразу удаляет файл.
static func take_run() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load("user://run.cfg") != OK:
		return {}
	var seed_found := int(cfg.get_value("run", "seed", 0))
	if seed_found <= 0:
		return {}
	var snap := {
		"seed": seed_found,
		"floor": int(cfg.get_value("run", "floor", 0)),
		"wave": int(cfg.get_value("run", "wave", 1)),
		"shopping": bool(cfg.get_value("run", "shopping", false)),
		"hp": int(cfg.get_value("run", "hp", 100)),
		"mag": int(cfg.get_value("run", "mag", 6)),
		"reserve": int(cfg.get_value("run", "reserve", 12)),
		"scale_v2": bool(cfg.get_value("run", "scale_v2", false)),
		"mag_size": int(cfg.get_value("run", "mag_size", 6)),
		"reload_level": int(cfg.get_value("run", "reload_level", 0)),
		"mag_level": int(cfg.get_value("run", "mag_level", 0)),
		"spread_level": int(cfg.get_value("run", "spread_level", 0)),
		"pierce_bonus": int(cfg.get_value("run", "pierce_bonus", 0)),
		"ricochet_bonus": int(cfg.get_value("run", "ricochet_bonus", 0)),
		"reload_move_level": int(cfg.get_value("run", "reload_move_level", 0)),
		"using_shotgun": bool(cfg.get_value("run", "using_shotgun", false)),
		"has_shotgun": bool(cfg.get_value("run", "has_shotgun", false)),
		"tube": int(cfg.get_value("run", "tube", 0)),
		"shotgun_reserve": int(cfg.get_value("run", "shotgun_reserve", 0)),
		"relics": String(cfg.get_value("run", "relics", "")),
		"gadget": String(cfg.get_value("run", "gadget", "")),
		"kit": bool(cfg.get_value("run", "kit", true)),
		"plates": int(cfg.get_value("run", "plates", 0)),
		"cover_level": int(cfg.get_value("run", "cover_level", 0)),
		"cover_bonus": int(cfg.get_value("run", "cover_bonus", 0)),
		"barrel_level": int(cfg.get_value("run", "barrel_level", 0)),
		"mode": String(cfg.get_value("run", "mode", "run")),
		"difficulty": String(cfg.get_value("run", "difficulty", "normal")),
		"mutators": String(cfg.get_value("run", "mutators", "")),
		"node": int(cfg.get_value("run", "node", -1)),
		"visited": String(cfg.get_value("run", "visited", "")),
		"done": String(cfg.get_value("run", "done", "")),
		"rewarded": String(cfg.get_value("run", "rewarded", "")),
	}
	if cfg.has_section_key("run", "scrap"):
		snap["scrap"] = int(cfg.get_value("run", "scrap", 0))
	if cfg.has_section_key("run", "slot_a"):
		snap["slot_a"] = String(cfg.get_value("run", "slot_a", "rifle"))
		snap["slot_b"] = String(cfg.get_value("run", "slot_b", ""))
		snap["active_slot"] = int(cfg.get_value("run", "active_slot", 0))
		snap["guns"] = String(cfg.get_value("run", "guns", ""))
	var folder := DirAccess.open("user://")
	if folder != null:
		folder.remove("run.cfg")
	return snap

## Запоминает режим, сложность, мутаторы и стартовый ствол до загрузки сцены.
func arm_rules(data: Dictionary) -> void:
	pending_rules = data.duplicate(true)

## Множитель здоровья рядовых по этажу.
func hp_mult() -> float:
	return _floor_factor(Config.FLOOR_HP) * hard_hp_mult()

## Множитель здоровья вида. Элита первого этажа слабее карточки.
func hp_mult_for(kind: String) -> float:
	if kind.begins_with("boss") or kind.begins_with("mini"):
		return hard_hp_mult()
	if kind == "elite" and floor_index <= 0:
		return float(Config.ELITE_FLOOR1_HP) / float(maxi(1, Config.ELITE_HP)) * hard_hp_mult()
	return hp_mult()

## Множитель тяжёлой сложности для здоровья.
func hard_hp_mult() -> float:
	return Config.HARD_HP if difficulty == &"hard" else 1.0

## Множитель урона врагов по этажу.
func damage_mult() -> float:
	return _floor_factor(Config.FLOOR_DAMAGE) * hard_damage_mult()

## Множитель тяжёлой сложности для урона.
func hard_damage_mult() -> float:
	return Config.HARD_DAMAGE if difficulty == &"hard" else 1.0

## Берёт множитель из таблицы этажа.
func _floor_factor(table: Array) -> float:
	if table.is_empty():
		return 1.0
	var index := clampi(floor_index, 0, table.size() - 1)
	return float(table[index])

## Цена с множителем этажа и сложности.
func priced(base: int) -> int:
	if base <= 0 or difficulty != &"hard":
		return base
	return maxi(1, int(round(float(base) * Config.HARD_PRICE)))

## Этот мутатор включён.
func has_mutator(id: StringName) -> bool:
	return mutators.has(id)

## Включён тактический режим.
func tactical_on() -> bool:
	return mode == &"tactical" or has_mutator(&"tactical")

## В комнатах могут быть случайные события.
func wants_events() -> bool:
	return difficulty == &"hard"

## Готовит бесконечный режим: открывает концы этажей.
func _settle_map() -> void:
	if mode != &"endless":
		var count := (run_map.get("floors", []) as Array).size()
		floor_index = clampi(floor_index, 0, maxi(0, count - 1))
		return
	Layout.open_endless(run_map)
	var floors: Array = run_map["floors"]
	while floor_index >= floors.size() and streams != null:
		Layout.grow(run_map, streams.map, floors.size())
	floor_index = clampi(floor_index, 0, maxi(0, floors.size() - 1))

## Применяет пакет правил после загрузки сцены.
func _adopt_rules() -> void:
	if pending_rules.is_empty():
		mode = &"run"
		difficulty = &"normal"
		start_gun = &"revolver"
		mutators.clear()
		return
	mode = StringName(String(pending_rules.get("mode", "run")))
	difficulty = StringName(String(pending_rules.get("difficulty", "normal")))
	start_gun = StringName(String(pending_rules.get("start_gun", "revolver")))
	_set_mutators(String(pending_rules.get("mutators", "")))
	pending_rules = {}

## Читает список мутаторов из строки сейва.
func _set_mutators(packed: String) -> void:
	mutators.clear()
	if packed == "":
		return
	for piece: String in packed.split(","):
		if piece != "":
			mutators.append(StringName(piece))

## Строка итога забега.
func summary() -> String:
	var elapsed := 0
	if started_msec > 0:
		elapsed = int((Time.get_ticks_msec() - started_msec) / 1000.0)
	var accuracy := 0
	if shots > 0:
		accuracy = int(round(float(hits) / float(shots) * 100.0))
	return "Этаж %d, %s\nУбийства %d, время %d с, точность %d%%\n%s\nСид %d" % [
		floor_index + 1, _room_text(), kills, elapsed, accuracy, reason, seed_value
	]

## Подпись текущей комнаты.
func _room_text() -> String:
	var row := current_node()
	if row.is_empty():
		return "карта"
	return Layout.room_title(StringName(row["type"]), false)

## Счётчик убийств.
func _on_kill(kind: StringName, _place: Vector3, _by_ap: bool) -> void:
	kills += 1
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		board.call(&"note_enemy", kind)

## Счётчик выстрелов.
func _on_shot(_is_ap: bool, _place: Vector3, _direction: Vector3) -> void:
	shots += 1

## Счётчик попаданий, если источник — игрок.
func _on_hit(_victim: StringName, source: StringName, _place: Vector3, _damage: int) -> void:
	if source == &"player_bullet":
		hits += 1
