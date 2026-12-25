## Ночная операция: оркестратор батареи, луча, слуха, патруля, скрытия, ПНВ.
## T включает луч, C заряжает 8 с. Батарея 240 с в темноте (FLASHLIGHT_BATTERY).
## Связан с: player.gd, enemy_shooter.gd (патруль), beam_check.gd.
## Док: docs/GLOSSARY.md; docs/IMPLEMENTED.md › Мир и состояния
extends Node

const Config := preload("res://scripts/data/config.gd")
const NightBattery := preload("res://scripts/world/night/night_battery.gd")
const NightBeam := preload("res://scripts/world/night/night_beam.gd")
const NightSense := preload("res://scripts/world/night/night_sense.gd")
const NightPatrol := preload("res://scripts/world/night/night_patrol.gd")
const NightVisibility := preload("res://scripts/world/night/night_visibility.gd")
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
var test_charge_held: bool = false
var _muzzle: float = 0.0
var _blink: float = 0.0
var _lit_by_floor: Dictionary = { }
var _search: Dictionary = { }
var _blind: Dictionary = { }
var _spot: SpotLight3D
var _hot: SpotLight3D
var _glow: OmniLight3D
var _flash: OmniLight3D
var _lamp_mesh: Node3D
var _lens: MeshInstance3D
var _player: Node3D
var _night_shade: bool = false
var _battery_mod := NightBattery.new()
var _beam_mod := NightBeam.new()
var _sense_mod := NightSense.new()
var _patrol_mod := NightPatrol.new()
var _vis_mod := NightVisibility.new()
var _nvg_mod := NightNvg.new()


## Встаёт в группу night и слушает выстрелы.
## Публичные имена для модулей (линтер считает `_` приватным).
## Хранение остаётся в `_поле`.
func apply_blind(body: Node3D, player: Node3D) -> void:
	_apply_blind(body, player)


var blind: Dictionary:
	get:
		return _blind
	set(value):
		_blind = value
var blink: float:
	get:
		return _blink
	set(value):
		_blink = value
var charge_need_release: bool:
	get:
		return _charge_need_release
	set(value):
		_charge_need_release = value


func close(a: Vector3, b: Vector3) -> bool:
	return _close(a, b)


var flash: OmniLight3D:
	get:
		return _flash
	set(value):
		_flash = value
var glow: OmniLight3D:
	get:
		return _glow
	set(value):
		_glow = value
var hot: SpotLight3D:
	get:
		return _hot
	set(value):
		_hot = value


func is_patrol(body: Node) -> bool:
	return _is_patrol(body)


func kind(body: Node) -> StringName:
	return _kind(body)


var lamp_mesh: Node3D:
	get:
		return _lamp_mesh
	set(value):
		_lamp_mesh = value
var lens: MeshInstance3D:
	get:
		return _lens
	set(value):
		_lens = value


func los(body: Node3D, target: Vector3) -> bool:
	return _los(body, target)


func mark(body: Node3D, on: bool) -> void:
	_mark(body, on)


var muzzle: float:
	get:
		return _muzzle
	set(value):
		_muzzle = value


func muzzle_lit(from: Vector3, to: Vector3) -> bool:
	return _muzzle_lit(from, to)


var night_shade: bool:
	get:
		return _night_shade
	set(value):
		_night_shade = value


func nvg_dots(body: Node3D) -> void:
	_nvg_dots(body)


func patrol_beam_on(body: Node3D, place: Vector3) -> bool:
	return _patrol_beam_on(body, place)


func patrol_light(body: Node3D) -> void:
	_patrol_light(body)


var player: Node3D:
	get:
		return _player
	set(value):
		_player = value


func player_beam_on(player: Node3D, place: Vector3) -> bool:
	return _player_beam_on(player, place)


var search: Dictionary:
	get:
		return _search
	set(value):
		_search = value
var spot: SpotLight3D:
	get:
		return _spot
	set(value):
		_spot = value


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


## Выбирает 1–2 освещённых помещения объекта и применяет свет текущей помещения.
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


## 1–2 освещённых узла из списка помещений объекта.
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


func can_shoot() -> bool:
	return _battery_mod.can_shoot(self)


func move_mult() -> float:
	return _battery_mod.move_mult(self)


func battery_ratio() -> float:
	return _battery_mod.battery_ratio(self)


func interrupt_charge() -> void:
	_battery_mod.interrupt_charge(self)


func hear_shot(place: Vector3) -> void:
	_sense_mod.hear_shot(self, place)


func hear_blast(place: Vector3) -> void:
	_sense_mod.hear_blast(self, place)


func hear_run(player: Node3D, running: bool) -> void:
	_sense_mod.hear_run(self, player, running)


func sees_player(body: Node3D, player: Node3D) -> bool:
	return _sense_mod.sees_player(self, body, player)


## Игрок видит это тело по ночным правилам (луч, вспышка, 2 м, патруль). Днём всегда да.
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


func hunt_point(body: Node3D, player: Node3D) -> Vector3:
	return _sense_mod.hunt_point(self, body, player)


func searching(body: Node3D) -> bool:
	return _sense_mod.searching(self, body)


func may_attack(body: Node3D, player: Node3D) -> bool:
	return _sense_mod.may_attack(self, body, player)


func on_patrol(body: Node) -> bool:
	return _patrol_mod.on_patrol(self, body)


func tick_night(body: CharacterBody3D, player: Node3D, pace: float) -> bool:
	return _patrol_mod.tick_night(self, body, player, pace)


func tick_lost(body: CharacterBody3D, player: Node3D, pace: float) -> bool:
	return _patrol_mod.tick_lost(self, body, player, pace)


func aim_error(body: Node3D) -> float:
	return _nvg_mod.aim_error(self, body)


func detect_reason(body: Node3D, player: Node3D) -> StringName:
	return _sense_mod.detect_reason(self, body, player)


func detected(body: Node3D, player: Node3D) -> bool:
	return _sense_mod.detected(self, body, player)


func camera_lit(place: Vector3, player: Node3D) -> bool:
	return _vis_mod.camera_lit(self, place, player)


func in_player_beam(player: Node3D, place: Vector3) -> bool:
	return _beam_mod.in_player_beam(self, player, place)


static func in_cone(from: Vector3, facing: Vector3, to: Vector3, reach: float, half: float) -> bool:
	return NightBeam.in_cone(from, facing, to, reach, half)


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


func _physics_process(_delta: float) -> void:
	if not active():
		return
	_paint_world()
	_paint_enemies()


func toggle_lamp() -> void:
	_battery_mod.toggle_lamp(self)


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


func _tick_charge(delta: float) -> void:
	_battery_mod.tick_charge(self, delta)


func _charge_held() -> bool:
	return _battery_mod.charge_held(self)


func _tick_battery(delta: float) -> void:
	_battery_mod.tick_battery(self, delta)


func _on_shot(_is_ap: bool, place: Vector3, _direction: Vector3) -> void:
	if active():
		hear_shot(place)


func _hear(place: Vector3, radius: float) -> void:
	_sense_mod.hear(self, place, radius)


func _age_search(delta: float) -> void:
	_sense_mod.age_search(self, delta)


func _age_blind(delta: float) -> void:
	_nvg_mod.age_blind(self, delta)


func _player_beam_on(player: Node3D, place: Vector3) -> bool:
	return _beam_mod.player_beam_on(self, player, place)


func _patrol_beam_on(body: Node3D, place: Vector3) -> bool:
	return _beam_mod.patrol_beam_on(self, body, place)


func _close(a: Vector3, b: Vector3) -> bool:
	return _beam_mod.close_to(a, b)


func _muzzle_lit(from: Vector3, to: Vector3) -> bool:
	return _beam_mod.muzzle_lit(self, from, to)


func _los(body: Node3D, target: Vector3) -> bool:
	return _beam_mod.los(body, target)


func _beam_clear(from_body: Node3D, from: Vector3, to: Vector3) -> bool:
	return _beam_mod.beam_clear(from_body, from, to)


func _kind(body: Node) -> StringName:
	if body == null:
		return &""
	var value: Variant = body.get(&"kind")
	if value == null and body.has_meta(&"kind"):
		value = body.get_meta(&"kind")
	if value == null:
		return &""
	return StringName(str(value))


func _apply_player_light() -> void:
	_beam_mod.apply_player_light(self)


func _ensure_lamp(player: Node3D) -> void:
	_beam_mod.ensure_lamp(self, player)


func _make_lamp_mesh() -> Node3D:
	return _beam_mod.make_lamp_mesh(self)


func _paint_world() -> void:
	_vis_mod.paint_world(self)


func _paint_enemies() -> void:
	_vis_mod.paint_enemies(self)


func _facing_us(body: Node3D, player: Node3D) -> bool:
	return _nvg_mod.facing_us(body, player)


func _set_meshes(body: Node, show: bool) -> void:
	_vis_mod.set_meshes(body, show)


func _shade_node(body: Node, dark: bool, revealed: bool = true) -> void:
	_vis_mod.shade_node(body, dark, revealed)


func _shade_mesh(mesh: MeshInstance3D, dark: bool, revealed: bool = true) -> void:
	_vis_mod.shade_mesh(mesh, dark, revealed)


func _player_shadow(dark: bool) -> void:
	_vis_mod.player_shadow(self, dark)


func _restore_shade() -> void:
	_vis_mod.restore_shade(self)


func _mark(body: Node3D, on: bool) -> void:
	_nvg_mod.mark(self, body, on)


func _body_lit(body: Node3D) -> bool:
	return _vis_mod.body_lit(self, body)


func _self_flash(body: Node) -> bool:
	return _vis_mod.self_flash(body)


func mark_flash(body: Node) -> void:
	_vis_mod.mark_flash(body)


func _nvg_dots(body: Node3D) -> void:
	_nvg_mod.nvg_dots(self, body)


func _apply_blind(body: Node3D, player: Node3D) -> void:
	_nvg_mod.apply_blind(self, body, player)


func _is_patrol(body: Node) -> bool:
	return _patrol_mod.is_patrol(self, body)


func arm_patrol(body: Node3D, rng: RandomNumberGenerator = null) -> void:
	_patrol_mod.arm_patrol(self, body, rng)


func _break_patrol(body: Node, player: Node3D) -> void:
	_patrol_mod.break_patrol(self, body, player)


func _flag(body: Node, key: StringName) -> bool:
	return _patrol_mod.flag(body, key)


func _set_flag(body: Node, key: StringName, on: bool) -> void:
	_patrol_mod.set_flag(body, key, on)


func _walk_patrol(body: CharacterBody3D) -> void:
	_patrol_mod.walk_patrol(self, body)


func _patrol_light(body: Node3D) -> void:
	_patrol_mod.patrol_light(self, body)


func _hide_gear(force: bool) -> void:
	_beam_mod.hide_gear(self, force)
