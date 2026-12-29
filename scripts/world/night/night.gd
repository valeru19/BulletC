## Оркестратор ночной операции: фонарь, батарея, слух, патруль, скрытие тел, ПНВ.
## Узел в группе night. Части: night_battery, night_beam, night_sense, night_patrol, night_visibility, night_nvg.
## Док: docs/IMPLEMENTED.md
extends Node

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает night_battery.gd.
const NightBattery := preload("res://scripts/world/night/night_battery.gd")
## Подключает night_beam.gd.
const NightBeam := preload("res://scripts/world/night/night_beam.gd")
## Подключает night_sense.gd.
const NightSense := preload("res://scripts/world/night/night_sense.gd")
## Подключает night_patrol.gd.
const NightPatrol := preload("res://scripts/world/night/night_patrol.gd")
## Подключает night_visibility.gd.
const NightVisibility := preload("res://scripts/world/night/night_visibility.gd")
## Подключает night_nvg.gd.
const NightNvg := preload("res://scripts/world/night/night_nvg.gd")

## Проверка без flow может включить сценарий сама.
var test_on: bool = false
## Помещение со штатным светом.
var room_lit: bool = false
## Фонарь включён.
var lamp_on: bool = true
## Секунды батареи.
var battery: float = Config.FLASHLIGHT_BATTERY
## Сейчас держат зарядку.
var charging: bool = false
## После урона зарядка ждёт отпускания клавиши.
var _charge_need_release: bool = false
## Проверка подменяет удержание клавиши зарядки.
var test_input: bool = false
## Проверка: зарядка считается зажатой.
var test_charge_held: bool = false
## Остаток вспышки дула.
var _muzzle: float = 0.0
## Часы мигания слабого фонаря.
var _blink: float = 0.0
## Освещённые узлы карты по номеру объекта.
var _lit_by_floor: Dictionary = { }
## Поиск после шума: точка и остаток времени.
var _search: Dictionary = { }
## Остаток ослепления тела.
var _blind: Dictionary = { }
## Основной конус фонаря.
var _spot: SpotLight3D
## Узкий яркий конус фонаря.
var _hot: SpotLight3D
## Слабый свет у линзы фонаря.
var _glow: OmniLight3D
## Свет вспышки дула.
var _flash: OmniLight3D
## Сетка фонаря на герое.
var _lamp_mesh: Node3D
## Линза фонаря.
var _lens: MeshInstance3D
## Тело героя.
var _player: Node3D
## Сейчас мир затемнён ночным скрытием.
var _night_shade: bool = false
## Модуль батареи и зарядки.
var _battery_mod := NightBattery.new()
## Модуль луча и лампы.
var _beam_mod := NightBeam.new()
## Модуль слуха и обнаружения.
var _sense_mod := NightSense.new()
## Модуль патруля стрелка.
var _patrol_mod := NightPatrol.new()
## Модуль скрытия мешей.
var _vis_mod := NightVisibility.new()
## Модуль ПНВ и ослепления.
var _nvg_mod := NightNvg.new()


## Публичная обёртка ослепления. Модули зовут её, потому что линтер считает `_` закрытым.
func apply_blind(body: Node3D, player: Node3D) -> void:
	_apply_blind(body, player)


## Публичный доступ к остатку ослепления.
var blind: Dictionary:
	get:
		return _blind
	set(value):
		_blind = value
## Публичный доступ к часам мигания.
var blink: float:
	get:
		return _blink
	set(value):
		_blink = value
## Публичный доступ к ожиданию отпускания зарядки.
var charge_need_release: bool:
	get:
		return _charge_need_release
	set(value):
		_charge_need_release = value


## Публичная обёртка: точки ближе FLASHLIGHT_CLOSE.
func close(a: Vector3, b: Vector3) -> bool:
	return _close(a, b)


## Публичный доступ к свету вспышки дула.
var flash: OmniLight3D:
	get:
		return _flash
	set(value):
		_flash = value
## Публичный доступ к свету линзы.
var glow: OmniLight3D:
	get:
		return _glow
	set(value):
		_glow = value
## Публичный доступ к узкому конусу.
var hot: SpotLight3D:
	get:
		return _hot
	set(value):
		_hot = value


## Публичная обёртка: стрелок сейчас на патруле.
func is_patrol(body: Node) -> bool:
	return _is_patrol(body)


## Публичная обёртка вида тела.
func kind(body: Node) -> StringName:
	return _kind(body)


## Публичный доступ к сетке фонаря.
var lamp_mesh: Node3D:
	get:
		return _lamp_mesh
	set(value):
		_lamp_mesh = value
## Публичный доступ к линзе.
var lens: MeshInstance3D:
	get:
		return _lens
	set(value):
		_lens = value


## Публичная обёртка прямой видимости.
func los(body: Node3D, target: Vector3) -> bool:
	return _los(body, target)


## Публичная обёртка маркера обнаружения.
func mark(body: Node3D, on: bool) -> void:
	_mark(body, on)


## Публичный доступ к остатку вспышки дула.
var muzzle: float:
	get:
		return _muzzle
	set(value):
		_muzzle = value


## Публичная обёртка засвета вспышкой дула.
func muzzle_lit(from: Vector3, to: Vector3) -> bool:
	return _muzzle_lit(from, to)


## Публичный доступ к флагу затемнения.
var night_shade: bool:
	get:
		return _night_shade
	set(value):
		_night_shade = value


## Публичная обёртка точек ПНВ на теле.
func nvg_dots(body: Node3D) -> void:
	_nvg_dots(body)


## Публичная обёртка: точка в конусе патруля.
func patrol_beam_on(body: Node3D, place: Vector3) -> bool:
	return _patrol_beam_on(body, place)


## Публичная обёртка лампы патруля.
func patrol_light(body: Node3D) -> void:
	_patrol_light(body)


## Публичный доступ к телу героя.
var player: Node3D:
	get:
		return _player
	set(value):
		_player = value


## Публичная обёртка: точка в луче фонаря героя.
func player_beam_on(player: Node3D, place: Vector3) -> bool:
	return _player_beam_on(player, place)


## Публичный доступ к поиску после шума.
var search: Dictionary:
	get:
		return _search
	set(value):
		_search = value
## Публичный доступ к основному конусу.
var spot: SpotLight3D:
	get:
		return _spot
	set(value):
		_spot = value


## Встаёт в группу night и слушает выстрелы на шине.
func _ready() -> void:
	add_to_group(&"night")
	process_priority = -80
	process_physics_priority = -80
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.connect(&"shot_fired", _on_shot)


## Узел ночи в дереве, если он есть.
static func host(tree: SceneTree) -> Node:
	if tree == null:
		return null
	return tree.get_first_node_in_group(&"night")


## Сценарий «Ночная операция» сейчас.
func active() -> bool:
	if test_on:
		return true
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return false
	return StringName(flow.get(&"mode")) == &"night"


## Новая операция: фонарь включён, батарея полная.
func begin() -> void:
	lamp_on = true
	battery = Config.FLASHLIGHT_BATTERY
	charging = false
	_charge_need_release = false
	room_lit = false
	_muzzle = 0.0
	_search.clear()
	_blind.clear()
	_lit_by_floor.clear()


## Выбирает освещённые помещения объекта и применяет свет текущей комнаты.
func enter_room() -> void:
	if not active():
		room_lit = true
		return
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		room_lit = false
		return
	var floor_n := int(flow.get(&"floor_index"))
	if not _lit_by_floor.has(floor_n):
		var floors: Array = (flow.get(&"run_map") as Dictionary).get("floors", [])
		var nodes: Array = []
		if floor_n >= 0 and floor_n < floors.size():
			nodes = floors[floor_n]["nodes"]
		_lit_by_floor[floor_n] = pick_lit(nodes, flow.get("streams").get("map"))
	var ids: PackedInt32Array = _lit_by_floor[floor_n]
	room_lit = ids.has(int(flow.get(&"node_id")))
	_search.clear()


## Освещённые узлы из списка помещений объекта, число между LIT_ROOMS_MIN и LIT_ROOMS_MAX.
static func pick_lit(nodes: Array, rng: RandomNumberGenerator) -> PackedInt32Array:
	var pool: PackedInt32Array = PackedInt32Array()
	for index: int in nodes.size():
		pool.append(index)
	if pool.is_empty():
		return pool
	var count := 1
	if pool.size() >= 2:
		count = rng.randi_range(Config.LIT_ROOMS_MIN, Config.LIT_ROOMS_MAX)
		count = mini(count, pool.size())
	var picked: PackedInt32Array = PackedInt32Array()
	for _i: int in count:
		var slot := rng.randi_range(0, pool.size() - 1)
		picked.append(pool[slot])
		pool.remove_at(slot)
	return picked


## Можно ли стрелять: зарядка фонаря запрещает спуск.
func can_shoot() -> bool:
	return _battery_mod.can_shoot(self)


## Множитель шага на зарядке фонаря.
func move_mult() -> float:
	return _battery_mod.move_mult(self)


## Доля батареи от нуля до единицы.
func battery_ratio() -> float:
	return _battery_mod.battery_ratio(self)


## Урон сбивает зарядку, пока клавишу не отпустят.
func interrupt_charge() -> void:
	_battery_mod.interrupt_charge(self)


## Выстрел: вспышка дула и слух в радиусе HEAR_SHOT.
func hear_shot(place: Vector3) -> void:
	_sense_mod.hear_shot(self, place)


## Взрыв слышен в радиусе HEAR_BLAST.
func hear_blast(place: Vector3) -> void:
	_sense_mod.hear_blast(self, place)


## Бег героя слышен в радиусе HEAR_RUN.
func hear_run(player: Node3D, running: bool) -> void:
	_sense_mod.hear_run(self, player, running)


## Враг видит героя по ночным правилам.
func sees_player(body: Node3D, player: Node3D) -> bool:
	return _sense_mod.sees_player(self, body, player)


## Игрок видит это тело по ночным правилам: луч, вспышка, близкая дистанция, патруль. Днём всегда да.
func player_sees(body: Node3D) -> bool:
	if body == null:
		return false
	if not active() or room_lit:
		return true
	if _vis_mod.body_lit(self, body):
		return true
	if _player != null and _vis_mod.camera_lit(self, body.global_position, _player):
		return true
	return false


## Куда идти врагу: игрок, last_known или точка блуждания.
func hunt_point(body: Node3D, player: Node3D) -> Vector3:
	return _sense_mod.hunt_point(self, body, player)


## У тела ещё идёт поиск после шума.
func searching(body: Node3D) -> bool:
	return _sense_mod.searching(self, body)


## Враг может бить: он видит героя.
func may_attack(body: Node3D, player: Node3D) -> bool:
	return _sense_mod.may_attack(self, body, player)


## Тело сейчас на патруле.
func on_patrol(body: Node) -> bool:
	return _patrol_mod.on_patrol(self, body)


## Ночной шаг тела: патруль, срыв патруля или поиск.
func tick_night(body: CharacterBody3D, player: Node3D, pace: float) -> bool:
	return _patrol_mod.tick_night(self, body, player, pace)


## Тело не видит героя и идёт к точке охоты.
func tick_lost(body: CharacterBody3D, player: Node3D, pace: float) -> bool:
	return _patrol_mod.tick_lost(self, body, player, pace)


## Добавка разброса прицела, пока тело ослеплено.
func aim_error(body: Node3D) -> float:
	return _nvg_mod.aim_error(self, body)


## Почему враг обнаружил героя: свет, ПНВ, дистанция, луч, шум, вспышка.
func detect_reason(body: Node3D, player: Node3D) -> StringName:
	return _sense_mod.detect_reason(self, body, player)


## Враг обнаружил героя.
func detected(body: Node3D, player: Node3D) -> bool:
	return _sense_mod.detected(self, body, player)


## Игрок видит точку: близко, вспышка или луч.
func camera_lit(place: Vector3, player: Node3D) -> bool:
	return _vis_mod.camera_lit(self, place, player)


## Точка в луче фонаря героя.
func in_player_beam(player: Node3D, place: Vector3) -> bool:
	return _beam_mod.in_player_beam(self, player, place)


## Точка в конусе без проверки стен.
static func in_cone(from: Vector3, facing: Vector3, to: Vector3, reach: float, half: float) -> bool:
	return NightBeam.in_cone(from, facing, to, reach, half)


## Кадр ночи: фонарь, зарядка, батарея, поиск, свет и скрытие.
func _process(delta: float) -> void:
	if not active():
		if _night_shade:
			_restore_shade()
			_night_shade = false
		_hide_gear(false)
		return
	if InputMap.has_action(&"flashlight") and Input.is_action_just_pressed(&"flashlight"):
		toggle_lamp()
	_player = get_tree().get_first_node_in_group(&"player") as Node3D
	_tick_charge(delta)
	_tick_battery(delta)
	_muzzle = maxf(0.0, _muzzle - delta)
	_blink += delta
	_age_search(delta)
	_age_blind(delta)
	_apply_player_light()
	_paint_world()
	_paint_enemies()


## В физическом кадре снова красит мир и врагов.
func _physics_process(_delta: float) -> void:
	if not active():
		return
	_paint_world()
	_paint_enemies()


## Переключает луч фонаря.
func toggle_lamp() -> void:
	_battery_mod.toggle_lamp(self)


## Рубильник: с шансом SWITCH_LIGHT_CHANCE включает свет помещения.
func try_switch_lights(rng: RandomNumberGenerator = null) -> bool:
	if not active():
		room_lit = true
		return true
	if room_lit:
		return true
	var roll := rng
	if roll == null:
		var flow := get_tree().get_first_node_in_group(&"flow")
		if flow != null and flow.get(&"streams") != null:
			roll = flow.get(&"streams").get(&"map")
	if roll == null:
		roll = RandomNumberGenerator.new()
		roll.randomize()
	if roll.randf() < Config.SWITCH_LIGHT_CHANCE:
		room_lit = true
		return true
	return false


## Тик зарядки батареи.
func _tick_charge(delta: float) -> void:
	_battery_mod.tick_charge(self, delta)


## Клавиша зарядки удерживается.
func _charge_held() -> bool:
	return _battery_mod.charge_held(self)


## Расход батареи в темноте при включённом луче.
func _tick_battery(delta: float) -> void:
	_battery_mod.tick_battery(self, delta)


## Выстрел на шине: если ночь активна, зовёт hear_shot.
func _on_shot(_is_ap: bool, place: Vector3, _direction: Vector3) -> void:
	if active():
		hear_shot(place)


## Слух в заданном радиусе.
func _hear(place: Vector3, radius: float) -> void:
	_sense_mod.hear(self, place, radius)


## Гасит таймеры поиска.
func _age_search(delta: float) -> void:
	_sense_mod.age_search(self, delta)


## Гасит таймеры ослепления.
func _age_blind(delta: float) -> void:
	_nvg_mod.age_blind(self, delta)


## Точка в луче фонаря героя.
func _player_beam_on(player: Node3D, place: Vector3) -> bool:
	return _beam_mod.player_beam_on(self, player, place)


## Точка в конусе патруля.
func _patrol_beam_on(body: Node3D, place: Vector3) -> bool:
	return _beam_mod.patrol_beam_on(self, body, place)


## Точки ближе FLASHLIGHT_CLOSE по полу.
func _close(a: Vector3, b: Vector3) -> bool:
	return _beam_mod.close_to(a, b)


## Вспышка дула ещё горит и точка в радиусе MUZZLE_FLASH_RANGE.
func _muzzle_lit(from: Vector3, to: Vector3) -> bool:
	return _beam_mod.muzzle_lit(self, from, to)


## Прямая видимость от тела к точке.
func _los(body: Node3D, target: Vector3) -> bool:
	return _beam_mod.los(body, target)


## Луч от тела к точке не упирается в стену.
func _beam_clear(from_body: Node3D, from: Vector3, to: Vector3) -> bool:
	return _beam_mod.beam_clear(from_body, from, to)


## Вид тела из поля kind или меты.
func _kind(body: Node) -> StringName:
	if body == null:
		return &""
	var value: Variant = body.get(&"kind")
	if value == null and body.has_meta(&"kind"):
		value = body.get_meta(&"kind")
	if value == null:
		return &""
	return StringName(str(value))


## Ставит лампы фонаря на героя и включает конус.
func _apply_player_light() -> void:
	_beam_mod.apply_player_light(self)


## Создаёт лампы и сетку фонаря на герое, если их нет.
func _ensure_lamp(player: Node3D) -> void:
	_beam_mod.ensure_lamp(self, player)


## Собирает сетку фонаря.
func _make_lamp_mesh() -> Node3D:
	return _beam_mod.make_lamp_mesh(self)


## Затемняет постройки и героя в тёмном помещении.
func _paint_world() -> void:
	_vis_mod.paint_world(self)


## Показывает врагов в свете, ставит ПНВ, лампу патруля и ослепление.
func _paint_enemies() -> void:
	_vis_mod.paint_enemies(self)


## Тело смотрит на героя.
func _facing_us(body: Node3D, player: Node3D) -> bool:
	return _nvg_mod.facing_us(body, player)


## Показывает или прячет сетки тела.
func _set_meshes(body: Node, show: bool) -> void:
	_vis_mod.set_meshes(body, show)


## Затемняет сетки узла и детей.
func _shade_node(body: Node, dark: bool, revealed: bool = true) -> void:
	_vis_mod.shade_node(body, dark, revealed)


## Затемняет одну сетку.
func _shade_mesh(mesh: MeshInstance3D, dark: bool, revealed: bool = true) -> void:
	_vis_mod.shade_mesh(mesh, dark, revealed)


## В темноте герой не отбрасывает тень.
func _player_shadow(dark: bool) -> void:
	_vis_mod.player_shadow(self, dark)


## Возвращает дневной вид сеток.
func _restore_shade() -> void:
	_vis_mod.restore_shade(self)


## Показывает или прячет маркер обнаружения.
func _mark(body: Node3D, on: bool) -> void:
	_nvg_mod.mark(self, body, on)


## Тело освещено лучом, вспышкой или конусом патруля.
func _body_lit(body: Node3D) -> bool:
	return _vis_mod.body_lit(self, body)


## Тело само светится: вспышка, замах, очередь, лазер.
func _self_flash(body: Node) -> bool:
	return _vis_mod.self_flash(body)


## Помечает тело вспышкой на время MUZZLE_FLASH.
func mark_flash(body: Node) -> void:
	_vis_mod.mark_flash(body)


## Точки ПНВ на теле.
func _nvg_dots(body: Node3D) -> void:
	_nvg_mod.nvg_dots(self, body)


## Луч героя в лицо ослепляет тело.
func _apply_blind(body: Node3D, player: Node3D) -> void:
	_nvg_mod.apply_blind(self, body, player)


## Стрелок без ПНВ на патруле.
func _is_patrol(body: Node) -> bool:
	return _patrol_mod.is_patrol(self, body)


## Ставит стрелку без ПНВ точки патруля.
func arm_patrol(body: Node3D, rng: RandomNumberGenerator = null) -> void:
	_patrol_mod.arm_patrol(self, body, rng)


## Срывает патруль и пишет поиск.
func _break_patrol(body: Node, player: Node3D) -> void:
	_patrol_mod.break_patrol(self, body, player)


## Флаг тела из поля или меты.
func _flag(body: Node, key: StringName) -> bool:
	return _patrol_mod.flag(body, key)


## Пишет флаг в мету и в поле, если поле есть.
func _set_flag(body: Node, key: StringName, on: bool) -> void:
	_patrol_mod.set_flag(body, key, on)


## Шаг стрелка по точкам патруля.
func _walk_patrol(body: CharacterBody3D) -> void:
	_patrol_mod.walk_patrol(self, body)


## Лампа конуса патруля.
func _patrol_light(body: Node3D) -> void:
	_patrol_mod.patrol_light(self, body)


## Прячет лампы и сетку фонаря.
func _hide_gear(force: bool) -> void:
	_beam_mod.hide_gear(self, force)
