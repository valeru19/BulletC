## Спавнит волну из каталога. В забеге по карте одна стычка на боевую комнату,
## точки берёт у генератора. Старый магазин между волнами остаётся для arm().
## Док: docs/DESIGN_BIBLE.md › 7. Масштаб; docs/IMPLEMENTED.md › Враги и комнаты
extends Node

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const Steer := preload("res://scripts/actors/steer.gd")

## Номер пачки.
var wave: int = 1
## Открыта лавка между пачками.
var shopping: bool = false
var cover_level: int = 0
var cover_bonus: int = 0
var barrel_level: int = 0
var run_seed: int = 0

var _queue: Array[String] = []
var _alive: int = 0
var _spawn_wait: float = 0.0
var _pool: Node = null
var _rng := RandomNumberGenerator.new()
var _event: StringName = &""
var _event_wait: float = 0.0
var _blackout_left: float = 0.0
var _armed: bool = false
var _room_mode: bool = false
var _points: Array[Vector3] = []
var _point_cursor: int = 0
var _pending_waves: Array = []
var _wave_gap: float = 0.0
var _couriers: int = 0
var _leash: float = 0.0


## Готовит генератор волн.
func _ready() -> void:
	add_to_group(&"waves")


## Включает волны комнаты: сид, номер пачки и открыта ли лавка.
func arm(events: RandomNumberGenerator, wave_index: int, shopping_flag: bool) -> void:
	_armed = true
	_rng = events
	wave = maxi(1, wave_index)
	run_seed = int(events.seed)
	shopping = false
	_queue.clear()
	_spawn_wait = 0.0
	_alive = 0
	if shopping_flag:
		_open_shop()
		return
	_queue = _compose(wave)
	if wave > 1:
		_arm_event()


## Принимает план пачек и точки спавна на этот бой.
func fight_waves(plan: Array, points: Array) -> void:
	_armed = true
	_room_mode = true
	shopping = false
	_event = &""
	_event_wait = 0.0
	_points.clear()
	for point: Vector3 in points:
		_points.append(point)
	_point_cursor = 0
	_pending_waves = plan.duplicate(true)
	_queue.clear()
	var rules := get_tree().get_first_node_in_group(&"flow")
	if rules != null:
		var streams: Object = rules.get(&"streams")
		if streams != null:
			_rng = streams.get(&"event")
	_couriers = 1
	_leash = 0.0
	_arm_event(true)
	_alive = 0
	_wave_gap = 0.0
	_begin_room_wave()


## Выпускает первую пачку комнаты.
func _begin_room_wave() -> void:
	if _pending_waves.is_empty():
		return
	var kinds: Array = _pending_waves.pop_front()
	var fresh: Array[String] = []
	for kind: Variant in kinds:
		fresh.append(String(kind))
	var flow := get_tree().get_first_node_in_group(&"flow")
	var doubled := flow != null and bool(flow.call(&"has_mutator", &"twins"))
	if doubled and not fresh.is_empty() and not fresh[0].begins_with("boss_") and not fresh[0].begins_with("mini_"):
		var copy: Array[String] = []
		for queued: String in fresh:
			copy.append(queued)
		for kind: String in copy:
			fresh.append(kind)
	for kind: String in fresh:
		_queue.append(kind)
	if _spawn_wait <= 0.0:
		_spawn_wait = 0.35
	_wave_gap = 0.0


## Старый вход одной пачки. Комната зовёт fight_waves.
func fight(kinds: Array, points: Array) -> void:
	_armed = true
	_room_mode = true
	shopping = false
	_event = &""
	_event_wait = 0.0
	_queue.clear()
	for kind: Variant in kinds:
		_queue.append(String(kind))
	_points.clear()
	for point: Vector3 in points:
		_points.append(point)
	_point_cursor = 0
	_alive = 0
	_spawn_wait = 0.35


## Гасит спавн. Живые остаются, новая пачка не выходит.
func stop_fight() -> void:
	_armed = false
	_room_mode = false
	shopping = false
	_event = &""
	_event_wait = 0.0
	if _blackout_left > 0.0:
		_blackout_left = 0.0
		var scene := get_tree().current_scene
		if scene != null:
			scene.call("set_blackout", false)
	_queue.clear()
	_pending_waves.clear()
	_wave_gap = 0.0


## Добавляет тела сверху плана, так босс зовёт свиту.
func reinforce() -> void:
	if cover_bonus > 0:
		_restore_covers()
	if barrel_level <= 0:
		return
	for node in get_tree().get_nodes_in_group(&"covers"):
		if not bool(node.get("explosive")):
			continue
		node.set("hp", int(node.get("hp")) + Config.BARREL_PLATE_HP)
		node.set("_max_hp", int(node.get("_max_hp")) + Config.BARREL_PLATE_HP)
		node.call("_refresh")


## Читает из сейва номер волны и уровни укрытий.
func apply_run(snap: Dictionary) -> void:
	cover_level = int(snap.get("cover_level", 0))
	cover_bonus = int(snap.get("cover_bonus", 0))
	barrel_level = int(snap.get("barrel_level", 0))
	_restore_covers()
	if barrel_level <= 0:
		return
	for node in get_tree().get_nodes_in_group(&"covers"):
		if not bool(node.get("explosive")):
			continue
		node.set("hp", int(node.get("hp")) + Config.BARREL_PLATE_HP)
		node.set("_max_hp", int(node.get("_max_hp")) + Config.BARREL_PLATE_HP)
		node.call("_refresh")


## По таймеру выпускает следующую пачку, даже если прошлая жива, и возвращает тех, кто за стеной.
func _physics_process(delta: float) -> void:
	if not _armed or not _match_running() or shopping:
		return
	_leash += delta
	if _leash >= 0.5:
		_leash = 0.0
		_corral()
	if _event_wait > 0.0:
		_event_wait -= delta
		if _event_wait <= 0.0:
			_fire_event()
	if _blackout_left > 0.0:
		_blackout_left -= delta
		if _blackout_left <= 0.0:
			var scene := get_tree().current_scene
			if scene != null:
				scene.call("set_blackout", false)
	if not _queue.is_empty():
		_spawn_wait -= delta
		if _spawn_wait <= 0.0:
			_spawn(_queue.pop_front())
			_spawn_wait = Config.SPAWN_INTERVAL
	if _alive > 0 and get_tree().get_nodes_in_group(&"enemies").is_empty():
		_alive = 0
	if _room_mode:
		if not _pending_waves.is_empty():
			_wave_gap += delta
			if _wave_gap >= Config.WAVE_PERIOD:
				_begin_room_wave()
			return
		if not _queue.is_empty() or _alive > 0 or _event_wait > 0.0:
			return
		_armed = false
		_room_mode = false
		if _blackout_left > 0.0:
			_blackout_left = 0.0
			var dark := get_tree().current_scene
			if dark != null:
				dark.call("set_blackout", false)
		var hud := get_tree().get_first_node_in_group(&"hud")
		if hud != null:
			hud.call("show_event", "")
		var room := get_tree().current_scene
		if room != null:
			room.call(&"room_cleared")
		return
	if not _queue.is_empty() or _alive > 0 or _event_wait > 0.0:
		return
	if wave >= Config.WAVE_COUNT:
		var scene := get_tree().current_scene
		if scene != null:
			scene.call("end_game", true)
		return
	_open_shop()


## Закрывает лавку и запускает следующую пачку.
func start_next_wave() -> void:
	if not shopping:
		return
	_restore_covers()
	shopping = false
	wave += 1
	_spawn_wait = 0.0
	_queue = _compose(wave)
	_arm_event()
	var shop := get_tree().get_first_node_in_group(&"shop")
	if shop != null:
		shop.call("close_shop")


## Бесплатное улучшение укрытий или бочек с тумбы.
func grant_offer(offer_id: StringName) -> bool:
	if offer_id == &"cover":
		if cover_level >= 1:
			return false
		cover_level = 1
		cover_bonus = Config.COVER_BONUS_HP
		_restore_covers()
		return true
	if offer_id != &"barrel" or barrel_level >= 1:
		return false
	barrel_level = 1
	for node in get_tree().get_nodes_in_group(&"covers"):
		if bool(node.get("explosive")):
			node.set("hp", int(node.get("hp")) + Config.BARREL_PLATE_HP)
			node.set("_max_hp", int(node.get("_max_hp")) + Config.BARREL_PLATE_HP)
			node.call("_refresh")
	return true


## Покупает чинку укрытий.
func try_buy_cover() -> bool:
	if cover_level >= 1:
		return false
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon == null or not bool(weapon.call("spend_reserve", _priced(Config.SHOP_COVER_COST))):
		return false
	cover_level = 1
	cover_bonus = Config.COVER_BONUS_HP
	_restore_covers()
	return true


## Открывает лавку между пачками.
func _open_shop() -> void:
	shopping = true
	var shop := get_tree().get_first_node_in_group(&"shop")
	if shop != null:
		shop.call("open_shop")


## Возвращает прочность укрытиям после чинки.
func _restore_covers() -> void:
	var max_hp: int = Config.COVER_HP + cover_bonus
	for node in get_tree().get_nodes_in_group(&"covers"):
		node.call("restore", max_hp)


## Сколько врагов этой комнаты ещё живы.
func remaining() -> int:
	return _alive + _queue.size()


## Один враг умер. Комната кончается, когда план исчерпан и живых нет.
func enemy_died() -> void:
	_alive -= 1
	if _alive < 0:
		_alive = 0


## Куда враги сдают свои пули.
func set_pool(pool: Node) -> void:
	_pool = pool


## Платное улучшение волны за скрап.
func try_buy_offer(offer_id: StringName) -> bool:
	if offer_id == &"cover":
		return try_buy_cover()
	if offer_id != &"barrel" or barrel_level >= 1:
		return false
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon == null or not bool(weapon.call("spend_reserve", _priced(Config.SHOP_BARREL_COST))):
		return false
	barrel_level = 1
	for node in get_tree().get_nodes_in_group(&"covers"):
		if bool(node.get("explosive")):
			node.set("hp", int(node.get("hp")) + Config.BARREL_PLATE_HP)
			node.set("_max_hp", int(node.get("_max_hp")) + Config.BARREL_PLATE_HP)
			node.call("_refresh")
	return true


## Улучшение волны уже на потолке.
func offer_closed(offer_id: StringName) -> bool:
	if offer_id == &"cover":
		return cover_level >= 1
	if offer_id == &"barrel":
		return barrel_level >= 1
	return false


## Заводит случайное событие комнаты.
func _arm_event(force: bool = false) -> void:
	if not force and wave <= 1:
		return
	_event = _pick_event()
	_event_wait = Config.EVENT_WARN_TIME
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		hud.call("show_event", _event_label(true))


## Включает событие: темнота, фланги или другая помеха.
func _fire_event() -> void:
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		hud.call("show_event", _event_label(false))
	var scene := get_tree().current_scene
	if _event == &"blackout" and scene != null:
		scene.call("set_blackout", true)
		_blackout_left = Config.BLACKOUT_TIME
	elif _event == &"breach":
		var extra := 3 if _hard_room() else 2
		for _i: int in extra:
			_spawn_flank("runner")
		if scene != null:
			scene.call("add_shake", Config.SHAKE_BREAK)
	elif _event == &"supply" and scene != null:
		scene.call("spawn_pickup", &"ammo", Vector3(0, 0.4, -6), Config.SUPPLY_AMMO, Config.SUPPLY_LIFE)
	elif _event == &"cache" and scene != null:
		scene.call("spawn_pickup", &"ammo", Vector3(0, 0.4, 0), Config.SUPPLY_AMMO, Config.SUPPLY_LIFE)
		var rules := get_tree().get_first_node_in_group(&"flow")
		if rules == null or not bool(rules.call(&"has_mutator", &"no_heal")):
			scene.call("spawn_pickup", &"heal", Vector3(0.7, 0.4, 0.4), Config.DROP_HEAL_AMOUNT, Config.SUPPLY_LIFE)
		_spawn_flank("charger")
	elif _event == &"flank":
		_spawn_flank("runner")
		_spawn_flank("shooter")
	elif _event == &"ambush":
		_spawn_flank("runner")
		_spawn_flank("sapper")
	_event = &""


## Строка события на панель.
func _event_label(warning: bool) -> String:
	var lines := preload("res://scripts/data/text_ru.gd")
	return lines.event_line(_event, warning)


## Какое событие выпало.
func _pick_event() -> StringName:
	var table: Array[StringName] = [&"supply", &"breach", &"flank", &"cache"]
	if _hard_room():
		table.append(&"ambush")
		table.append(&"blackout")
	return table[_rng.randi() % table.size()]


## Комната элиты, мини-босса или босса.
func _hard_room() -> bool:
	var flow := get_tree().get_first_node_in_group(&"flow")
	return flow != null and flow.get(&"difficulty") == &"hard"


## Ставит врага сбоку, не на обычной точке.
func _spawn_flank(kind: String) -> void:
	var side := 7.0 if _rng.randf() < 0.5 else -7.0
	var at := Vector3(side, 0.9, -2.0)
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player != null:
		at = player.global_position + Vector3(side, 0.0, -3.0)
		at.y = 0.9
	_spawn(kind, at)


## Телепортирует врага внутрь стен и обнуляет его скорость.
func _corral() -> void:
	var pad := Config.ENEMY_RADIUS + 1.1
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var body := node as Node3D
		if body == null:
			continue
		var held := Steer.inside(body.global_position, pad)
		if held.distance_squared_to(body.global_position) <= 0.01:
			continue
		body.global_position = held
		var actor := body as CharacterBody3D
		if actor != null:
			actor.velocity = Vector3.ZERO


## Собирает виды одной пачки по номеру.
func _compose(index: int) -> Array[String]:
	var row_index: int = clampi(index, 1, Catalog.WAVES.size()) - 1
	var row: Dictionary = Catalog.WAVES[row_index]
	var list: Array[String] = []
	for key: Variant in row.keys():
		for _i: int in int(row[key]):
			list.append(String(key))
	return list


## Ставит одно дополнительное тело в точку.
func spawn_extra(kind: String, at: Vector3) -> Node:
	return _spawn(kind, at)


## Создаёт врага и сразу ставит его внутрь арены.
func _spawn(kind: String, at: Variant = null) -> Node:
	var base := kind
	var marks: Array = []
	if kind.contains("@"):
		var parts := kind.split("@")
		base = parts[0]
		for piece: String in parts[1].split("+"):
			marks.append(StringName(piece))
	var row: Dictionary = Catalog.ENEMIES.get(StringName(base), {})
	if row.is_empty():
		return null
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set("kind", StringName(base))
	var flow := get_tree().get_first_node_in_group(&"flow")
	var hp_scale := 1.0
	if flow != null:
		hp_scale = float(flow.call(&"hp_mult_for", base))
	body.set("hp", maxi(1, int(round(float(row["hp"]) * hp_scale))))
	body.set("speed", float(row["speed"]))
	body.set("color", row["color"])
	body.set("affixes", marks)
	if row.has("behavior"):
		body.set("behavior", row["behavior"])
	if row.has("title"):
		body.set("title", String(row["title"]))
	if row.has("phases"):
		body.set("phases", int(row["phases"]))
	if row.has("melee_damage"):
		body.set("melee_damage", int(row["melee_damage"]))
		body.set("melee_range", float(row["melee_range"]))
		body.set("melee_cooldown", float(row["melee_cooldown"]))
	if bool(row.get("uses_pool", false)):
		body.set("bullet_pool", _pool)
	if row.has("behavior"):
		pass
	elif base == "runner":
		body.set("hunt_speed", float(row["hunt_speed"]))
		body.set("melee_damage", int(row["melee_damage"]))
		body.set("melee_range", float(row["melee_range"]))
		body.set("melee_cooldown", float(row["melee_cooldown"]))
	else:
		body.set("fire_range", float(row["fire_range"]))
		body.set("fire_interval", float(row["fire_interval"]))
		body.set("hunt_interval", float(row["hunt_interval"]))
		body.set("shot_damage", int(row["shot_damage"]))
		body.set("retarget_interval", float(row["retarget_interval"]))
		body.set("bullet_pool", _pool)
	var pad := Config.ENEMY_RADIUS + 1.1
	var spot := _edge_position()
	if at is Vector3:
		spot = at
	elif _room_mode and not _points.is_empty():
		spot = _points[_point_cursor % _points.size()]
		_point_cursor += 1
	var parent := get_parent()
	if parent == null:
		return null
	parent.add_child(body)
	body.global_position = Steer.inside(spot, pad)
	_mark_courier(body, base)
	if _pool != null:
		# Считаются раньше пуль, чтобы убийство в этом кадре ещё не открыло магазин.
		parent.move_child(body, _pool.get_index())
	_alive += 1
	return body


## Помечает врага, с которого может упасть особая коробка.
func _mark_courier(body: Node, base: String) -> void:
	if _couriers <= 0 or not _room_mode:
		return
	if base.begins_with("boss") or base.begins_with("mini") or base == "swarm":
		return
	_couriers -= 1
	body.set_meta(&"courier", true)


## Цена улучшения волны с множителем этажа.
func _priced(base: int) -> int:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return base
	return int(flow.call(&"priced", base))


## Точка у края комнаты для фланга.
func _edge_position() -> Vector3:
	var limit: float = Config.ARENA_HALF_EXTENT - Config.SPAWN_EDGE_INSET
	var height: float = Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var fallback := Vector3(limit, height, 0.0)
	for _attempt: int in Config.SPAWN_ATTEMPTS:
		var along: float = randf_range(-limit, limit)
		var pos := fallback
		match randi() % Config.ARENA_SIDE_COUNT:
			0:
				pos = Vector3(along, height, -limit)
			1:
				pos = Vector3(along, height, limit)
			2:
				pos = Vector3(-limit, height, along)
			_:
				pos = Vector3(limit, height, along)
		if player == null or player.global_position.distance_to(pos) >= Config.SPAWN_MIN_PLAYER_DISTANCE:
			return pos
	return fallback


## Бой идёт, спавн имеет смысл.
func _match_running() -> bool:
	return RunState.is_running(get_tree())
