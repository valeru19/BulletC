## Ночная операция: батарея, конус фонаря, слух, скрытие вне света.
## ПНВ видит в темноте. Луч упирается в стены и укрытия.
## T включает луч, C заряжает 8 с. Батарея 240 с в темноте (FLASHLIGHT_BATTERY).
## Связан с: player.gd, enemy_shooter.gd (патруль), beam_check.gd.
## Док: docs/GLOSSARY.md; docs/IMPLEMENTED.md › Мир и состояния
extends Node

const Config := preload("res://scripts/data/config.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const Steer := preload("res://scripts/actors/steer.gd")
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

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


## Встаёт в группу night и слушает выстрелы.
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


## Можно ли стрелять: зарядка фонаря запрещает спуск.
func can_shoot() -> bool:
	return not (active() and charging)


## Множитель шага на зарядке.
func move_mult() -> float:
	if active() and charging:
		return Config.CHARGE_MOVE
	return 1.0


## Доля батареи 0…1.
func battery_ratio() -> float:
	if Config.FLASHLIGHT_BATTERY <= 0.0:
		return 0.0
	return clampf(battery / Config.FLASHLIGHT_BATTERY, 0.0, 1.0)


## Урон сбивает зарядку, прогресс батареи остаётся. Повтор — только новое нажатие.
func interrupt_charge() -> void:
	charging = false
	_charge_need_release = true


## Вспышка выстрела и шум выстрела.
func hear_shot(place: Vector3) -> void:
	_muzzle = Config.MUZZLE_FLASH
	_hear(place, Config.HEAR_SHOT)


## Шум взрыва.
func hear_blast(place: Vector3) -> void:
	_hear(place, Config.HEAR_BLAST)


## Шум бега, если скорость и ход это бег, не шаг и не уклонение.
func hear_run(player: Node3D, running: bool) -> void:
	if not running:
		return
	_hear(player.global_position, Config.HEAR_RUN)


## Противник видит игрока: ПНВ, свет помещения, близость, луч, вспышка.
func sees_player(body: Node3D, player: Node3D) -> bool:
	if not active() or room_lit:
		return true
	if body == null or player == null:
		return false
	if not _los(body, player.global_position):
		return false
	if Catalog.nvg(_kind(body)):
		return true
	if _close(body.global_position, player.global_position):
		return true
	if _muzzle_lit(player.global_position, body.global_position):
		return true
	if _player_beam_on(player, body.global_position):
		return true
	if _patrol_beam_on(body, player.global_position):
		return true
	return false


## Точка поиска или позиция игрока, если его видно.
func hunt_point(body: Node3D, player: Node3D) -> Vector3:
	if sees_player(body, player):
		return player.global_position
	var id := body.get_instance_id()
	if _search.has(id):
		return (_search[id] as Dictionary).get("pos", body.global_position)
	return body.global_position


## Идёт к звуку и ещё не видит.
func searching(body: Node3D) -> bool:
	return _search.has(body.get_instance_id())


## Можно бить и стрелять только по видимой цели.
func may_attack(body: Node3D, player: Node3D) -> bool:
	return sees_player(body, player)


## Стрелок сейчас в состоянии патруля.
func on_patrol(body: Node) -> bool:
	return _is_patrol(body)


## Патруль или поиск. true — обычный ИИ пропускает кадр.
func tick_night(body: CharacterBody3D, player: Node3D, pace: float) -> bool:
	if not active() or room_lit:
		return false
	if _is_patrol(body):
		if searching(body) or sees_player(body, player):
			_break_patrol(body, player)
		else:
			_walk_patrol(body)
			return true
	return tick_lost(body, player, pace)


## Кадр поиска: идёт к звуку, не стреляет. true — обычный ИИ пропускает кадр.
func tick_lost(body: CharacterBody3D, player: Node3D, pace: float) -> bool:
	if not active() or room_lit:
		return false
	if sees_player(body, player):
		return false
	var dest := hunt_point(body, player)
	var step := dest - body.global_position
	step.y = 0.0
	if step.length() > Config.AIM_RAY_EPSILON:
		var direction := step / step.length()
		body.velocity = Vector3(direction.x, 0.0, direction.z) * pace
		var aim := body.global_position + direction
		aim.y = body.global_position.y
		if body.global_position.distance_squared_to(aim) >= Config.AIM_RAY_EPSILON:
			body.look_at(aim, Vector3.UP)
	else:
		body.velocity = Vector3.ZERO
	body.move_and_slide()
	Steer.unstick(body)
	Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
	return true


## Штраф разброса от луча в лицо.
func aim_error(body: Node3D) -> float:
	var left := float(_blind.get(body.get_instance_id(), 0.0))
	if left <= 0.0:
		return 0.0
	if Catalog.nvg(_kind(body)):
		return Config.BLIND_SPREAD_NVG
	return Config.BLIND_SPREAD


## Почему тело считает игрока обнаруженным: nvg, light, noise, distance, ray.
func detect_reason(body: Node3D, player: Node3D) -> StringName:
	if not active() or body == null or player == null:
		return &""
	if room_lit:
		return &"light"
	if Catalog.nvg(_kind(body)) and _los(body, player.global_position):
		return &"nvg"
	if _close(body.global_position, player.global_position) and _los(body, player.global_position):
		return &"distance"
	if _player_beam_on(player, body.global_position):
		return &"light"
	if _is_patrol(body) and _patrol_beam_on(body, player.global_position):
		return &"ray"
	if searching(body):
		return &"noise"
	if _muzzle_lit(player.global_position, body.global_position) and _los(
		body, player.global_position
	):
		return &"flash"
	if sees_player(body, player):
		return &"light"
	return &""


## Иконка «видит игрока» должна быть над телом.
func detected(body: Node3D, player: Node3D) -> bool:
	return active() and sees_player(body, player)


## Камера видит предмет: свет, луч или 1–2 м.
func camera_lit(place: Vector3, player: Node3D) -> bool:
	if not active() or room_lit:
		return true
	if player == null:
		return false
	if _close(player.global_position, place):
		return true
	if _muzzle_lit(player.global_position, place):
		return true
	return _player_beam_on(player, place)


## Луч попадает в точку: конус, дальность, не сквозь укрытие.
func in_player_beam(player: Node3D, place: Vector3) -> bool:
	return _player_beam_on(player, place)


## Конус без луча в мир: для проверок геометрии.
static func in_cone(from: Vector3, facing: Vector3, to: Vector3, reach: float, half: float) -> bool:
	var offset := to - from
	offset.y = 0.0
	facing.y = 0.0
	if offset.length() > reach or facing.length_squared() < 0.0001:
		return false
	return facing.normalized().dot(offset.normalized()) >= cos(half)


## Зарядка и батарея, свет, скрытие, маркеры.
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


## После _paint врагов: иначе эмиссия снова 1.6 и тела светят как лампы.
func _physics_process(_delta: float) -> void:
	if not active():
		return
	_paint_world()
	_paint_enemies()


## T включает или гасит луч.
func toggle_lamp() -> void:
	if not active():
		return
	lamp_on = not lamp_on


## Рубильник: свет с шансом SWITCH_LIGHT_CHANCE. Турель гасит сцена.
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
	var held := _charge_held()
	if _charge_need_release:
		if not held:
			_charge_need_release = false
		charging = false
		return
	charging = held
	if not held:
		return
	battery = minf(
		Config.FLASHLIGHT_BATTERY,
		battery + (Config.FLASHLIGHT_BATTERY / Config.FLASHLIGHT_CHARGE) * delta,
	)


func _charge_held() -> bool:
	if test_input:
		return test_charge_held
	return (
		InputMap.has_action(&"flashlight_charge") and Input.is_action_pressed(&"flashlight_charge")
	)


func _tick_battery(delta: float) -> void:
	if room_lit or charging or not lamp_on:
		return
	battery = maxf(0.0, battery - delta)


func _on_shot(_is_ap: bool, place: Vector3, _direction: Vector3) -> void:
	if active():
		hear_shot(place)


func _hear(place: Vector3, radius: float) -> void:
	if not active():
		return
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var body := node as Node3D
		if body == null:
			continue
		if body.global_position.distance_to(place) > radius:
			continue
		_search[body.get_instance_id()] = { "pos": place, "left": Config.SEARCH_TIME }


func _age_search(delta: float) -> void:
	var drop: Array[int] = []
	for id: Variant in _search.keys():
		var row: Dictionary = _search[id]
		row["left"] = float(row.get("left", 0.0)) - delta
		if float(row["left"]) <= 0.0:
			drop.append(int(id))
		else:
			_search[id] = row
	for id: int in drop:
		_search.erase(id)


func _age_blind(delta: float) -> void:
	var drop: Array[int] = []
	for id: Variant in _blind.keys():
		var left := float(_blind[id]) - delta
		if left <= 0.0:
			drop.append(int(id))
		else:
			_blind[id] = left
	for id: int in drop:
		_blind.erase(id)


func _player_beam_on(player: Node3D, place: Vector3) -> bool:
	if not lamp_on or battery <= 0.0:
		return false
	var facing := -player.global_transform.basis.z
	var reach := Config.FLASHLIGHT_RANGE
	if battery_ratio() < Config.FLASHLIGHT_LOW:
		reach = Config.FLASHLIGHT_RANGE_LOW
	if not in_cone(player.global_position, facing, place, reach, Config.FLASHLIGHT_HALF):
		return false
	return _beam_clear(player, player.global_position, place)


func _patrol_beam_on(body: Node3D, place: Vector3) -> bool:
	if not _is_patrol(body):
		return false
	var facing := -body.global_transform.basis.z
	if not in_cone(body.global_position, facing, place, Config.PATROL_RANGE, Config.PATROL_HALF):
		return false
	return _beam_clear(body, body.global_position, place)


func _close(a: Vector3, b: Vector3) -> bool:
	var offset := a - b
	offset.y = 0.0
	return offset.length() <= Config.FLASHLIGHT_CLOSE


func _muzzle_lit(from: Vector3, to: Vector3) -> bool:
	if _muzzle <= 0.0:
		return false
	var offset := from - to
	offset.y = 0.0
	return offset.length() <= Config.MUZZLE_FLASH_RANGE


func _los(body: Node3D, target: Vector3) -> bool:
	if body.get_world_3d() == null:
		return true
	return Steer.sees(body, target)


func _beam_clear(from_body: Node3D, from: Vector3, to: Vector3) -> bool:
	var world := from_body.get_world_3d()
	if world == null:
		return true
	var eye := from
	eye.y = Config.ENEMY_EYE_HEIGHT
	var dest := to
	dest.y = Config.ENEMY_EYE_HEIGHT
	var params := PhysicsRayQueryParameters3D.create(eye, dest)
	params.collision_mask = Config.MASK_SOLID
	if from_body is CollisionObject3D:
		params.exclude = [(from_body as CollisionObject3D).get_rid()]
	var hit := world.direct_space_state.intersect_ray(params)
	if hit.is_empty():
		return true
	var collider := hit.get("collider") as Node
	if collider != null and (collider.is_in_group(&"player") or collider.is_in_group(&"enemies")):
		return true
	return false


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
	if _player == null:
		return
	_ensure_lamp(_player)
	var mount := Vector3(-0.22, 0.16, -0.58)
	_spot.position = mount
	_spot.rotation = Vector3.ZERO
	_hot.position = mount
	_hot.rotation = Vector3.ZERO
	_glow.position = mount
	_flash.position = Vector3(0.28, 0.2, -0.95)
	if is_instance_valid(_lamp_mesh):
		_lamp_mesh.position = mount
	var ratio := battery_ratio()
	var low := ratio < Config.FLASHLIGHT_LOW
	var blink_on := not low or int(_blink * 6.0) % 2 == 0
	var cone := lamp_on and battery > 0.0 and not room_lit and blink_on
	var reach := Config.FLASHLIGHT_RANGE_LOW if low else Config.FLASHLIGHT_RANGE
	var hot_reach := Config.FLASHLIGHT_HOT_RANGE
	if low:
		hot_reach = minf(hot_reach, reach)
	_spot.visible = cone
	_spot.spot_range = reach
	_spot.spot_angle = rad_to_deg(Config.FLASHLIGHT_HALF)
	_spot.spot_attenuation = Config.FLASHLIGHT_ATTEN
	_spot.light_energy = Config.FLASHLIGHT_ENERGY if cone else 0.0
	_spot.light_color = Color(1.0, 0.96, 0.88)
	_spot.shadow_enabled = cone
	_hot.visible = cone
	_hot.spot_range = hot_reach
	_hot.spot_angle = rad_to_deg(Config.FLASHLIGHT_HOT_HALF)
	_hot.spot_attenuation = 1.1
	_hot.light_energy = Config.FLASHLIGHT_HOT_ENERGY if cone else 0.0
	_hot.light_color = Color(1.0, 0.97, 0.9)
	_hot.shadow_enabled = false
	_glow.visible = cone
	_glow.omni_range = 0.55
	_glow.omni_attenuation = 3.0
	_glow.light_energy = Config.FLASHLIGHT_LENS_OMNI if cone else 0.0
	_glow.shadow_enabled = false
	if is_instance_valid(_lamp_mesh):
		_lamp_mesh.visible = active() and not room_lit
	if is_instance_valid(_lens):
		var mat := _lens.material_override as StandardMaterial3D
		if mat != null:
			mat.emission_energy_multiplier = 8.0 if cone else 0.15
			mat.albedo_color = Color(1.0, 0.95, 0.82) if cone else Color(0.35, 0.32, 0.28)
	var flash_on := _muzzle > 0.0 and not room_lit
	_flash.visible = flash_on
	_flash.omni_range = Config.MUZZLE_FLASH_RANGE
	_flash.omni_attenuation = Config.FLASHLIGHT_ATTEN
	_flash.light_energy = Config.MUZZLE_LIGHT_ENERGY if flash_on else 0.0
	_flash.shadow_enabled = flash_on


func _ensure_lamp(player: Node3D) -> void:
	if not is_instance_valid(_spot) or _spot.get_parent() != player:
		if is_instance_valid(_spot):
			_spot.queue_free()
		_spot = SpotLight3D.new()
		_spot.spot_angle = rad_to_deg(Config.FLASHLIGHT_HALF)
		_spot.spot_attenuation = Config.FLASHLIGHT_ATTEN
		_spot.shadow_enabled = true
		_spot.shadow_bias = 0.04
		_spot.shadow_normal_bias = 1.0
		_spot.light_volumetric_fog_energy = 0.0
		player.add_child(_spot)
	if not is_instance_valid(_hot) or _hot.get_parent() != player:
		if is_instance_valid(_hot):
			_hot.queue_free()
		_hot = SpotLight3D.new()
		_hot.spot_angle = rad_to_deg(Config.FLASHLIGHT_HOT_HALF)
		_hot.spot_attenuation = 1.1
		_hot.shadow_enabled = false
		_hot.light_volumetric_fog_energy = 0.0
		player.add_child(_hot)
	if not is_instance_valid(_glow) or _glow.get_parent() != player:
		if is_instance_valid(_glow):
			_glow.queue_free()
		_glow = OmniLight3D.new()
		_glow.omni_range = 0.55
		_glow.shadow_enabled = false
		player.add_child(_glow)
	if not is_instance_valid(_flash) or _flash.get_parent() != player:
		if is_instance_valid(_flash):
			_flash.queue_free()
		_flash = OmniLight3D.new()
		_flash.omni_range = Config.MUZZLE_FLASH_RANGE
		_flash.shadow_enabled = true
		player.add_child(_flash)
	if not is_instance_valid(_lamp_mesh) or _lamp_mesh.get_parent() != player:
		if is_instance_valid(_lamp_mesh):
			_lamp_mesh.queue_free()
		_lamp_mesh = _make_lamp_mesh()
		player.add_child(_lamp_mesh)


func _make_lamp_mesh() -> Node3D:
	var hold := Node3D.new()
	hold.name = "FlashLamp"
	var body := MeshInstance3D.new()
	body.set_meta(&"night_keep", true)
	var tube := CylinderMesh.new()
	tube.top_radius = 0.032
	tube.bottom_radius = 0.038
	tube.height = 0.16
	body.mesh = tube
	body.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	body.position = Vector3(0.0, 0.0, 0.04)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shell := StandardMaterial3D.new()
	shell.albedo_color = Color(0.12, 0.12, 0.13)
	shell.metallic = 0.55
	shell.roughness = 0.35
	body.material_override = shell
	hold.add_child(body)
	_lens = MeshInstance3D.new()
	_lens.set_meta(&"night_keep", true)
	var glass := SphereMesh.new()
	glass.radius = 0.03
	glass.height = 0.06
	_lens.mesh = glass
	_lens.position = Vector3(0.0, 0.0, -0.06)
	_lens.scale = Vector3(1.0, 1.0, 0.45)
	_lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lens.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var lens_mat := StandardMaterial3D.new()
	lens_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lens_mat.albedo_color = Color(1.0, 0.95, 0.82)
	lens_mat.emission_enabled = true
	lens_mat.emission = Color(1.0, 0.95, 0.82)
	lens_mat.emission_energy_multiplier = 8.0
	_lens.material_override = lens_mat
	hold.add_child(_lens)
	return hold


func _paint_world() -> void:
	var dark := not room_lit
	_night_shade = dark
	for group: StringName in [&"pickups", &"doors", &"covers", &"goods", &"fixtures", &"hazards"]:
		for node in get_tree().get_nodes_in_group(group):
			var body := node as Node3D
			if body == null:
				continue
			_shade_node(body, dark)
	if _player != null:
		_shade_node(_player, dark)
		_player_shadow(dark)


func _paint_enemies() -> void:
	var dark := not room_lit
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var body := node as Node3D
		if body == null:
			continue
		var shown := not dark or _body_lit(body)
		_shade_node(body, dark, shown)
		_mark(body, false)
		_nvg_dots(body)
		_patrol_light(body)
		if _player != null:
			_apply_blind(body, _player)
			if sees_player(body, _player):
				_search.erase(body.get_instance_id())


func _facing_us(body: Node3D, player: Node3D) -> bool:
	var to_player := player.global_position - body.global_position
	to_player.y = 0.0
	var face := -body.global_transform.basis.z
	face.y = 0.0
	if to_player.length_squared() < 0.01 or face.length_squared() < 0.01:
		return false
	return face.normalized().dot(to_player.normalized()) > 0.35


func _set_meshes(body: Node, show: bool) -> void:
	_shade_node(body, false)
	for child in body.get_children():
		if child is MeshInstance3D:
			var mesh := child as MeshInstance3D
			if mesh.has_meta(&"night_keep"):
				mesh.visible = true
			else:
				mesh.visible = show
		elif child is SpotLight3D or child is OmniLight3D:
			pass


func _shade_node(body: Node, dark: bool, revealed: bool = true) -> void:
	for child in body.get_children():
		if child is MeshInstance3D:
			_shade_mesh(child as MeshInstance3D, dark, revealed)
		elif child is Node:
			_shade_node(child, dark, revealed)


func _shade_mesh(mesh: MeshInstance3D, dark: bool, revealed: bool = true) -> void:
	if mesh.has_meta(&"night_keep"):
		mesh.visible = true
		return
	var mat := mesh.material_override as StandardMaterial3D
	if mat == null:
		mesh.visible = revealed or not dark
		return
	if not mesh.has_meta(&"night_emit"):
		var energy := mat.emission_energy_multiplier
		mesh.set_meta(&"night_emit", energy)
		if energy > 2.8:
			mesh.set_meta(&"night_signal", true)
	if mesh.has_meta(&"night_signal"):
		mesh.visible = true
		return
	if mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		mesh.visible = revealed or not dark
		return
	if dark and not revealed:
		mesh.visible = false
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mat.emission_enabled = false
		mat.emission_energy_multiplier = 0.0
		return
	mesh.visible = true
	mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED if dark else GeometryInstance3D.GI_MODE_STATIC
	mat.emission_enabled = not dark
	if dark:
		mat.emission_energy_multiplier = 0.0
	else:
		mat.emission_energy_multiplier = float(mesh.get_meta(&"night_emit"))


func _player_shadow(dark: bool) -> void:
	if _player == null:
		return
	var mode := (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if dark
		else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	)
	for child in _player.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).cast_shadow = mode


func _restore_shade() -> void:
	for group: StringName in [
		&"pickups", &"doors", &"covers", &"goods", &"fixtures", &"hazards", &"enemies"
	]:
		for node in get_tree().get_nodes_in_group(group):
			_shade_node(node, false)
	if _player != null:
		_shade_node(_player, false)
		_player_shadow(false)


func _mark(body: Node3D, on: bool) -> void:
	var mark := body.get_node_or_null("DetectMark") as MeshInstance3D
	if mark == null:
		mark = MeshInstance3D.new()
		mark.name = "DetectMark"
		mark.set_meta(&"night_keep", true)
		var mesh := PrismMesh.new()
		mesh.size = Vector3(0.28, 0.22, 0.28)
		mark.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.95, 0.2, 0.15)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mark.material_override = mat
		mark.position = Vector3(0.0, Config.ENEMY_HEIGHT * 0.5 + 0.45, 0.0)
		body.add_child(mark)
	mark.visible = on


func _body_lit(body: Node3D) -> bool:
	if _self_flash(body):
		return true
	if _player != null:
		if _player_beam_on(_player, body.global_position):
			return true
		if _muzzle_lit(_player.global_position, body.global_position):
			return true
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var other := node as Node3D
		if other == null or other == body or not _is_patrol(other):
			continue
		var facing := -other.global_transform.basis.z
		if in_cone(
			other.global_position,
			facing,
			body.global_position,
			Config.PATROL_RANGE,
			Config.PATROL_HALF
		):
			return true
	return false


func _self_flash(body: Node) -> bool:
	if body.has_meta(&"night_flash") and Time.get_ticks_msec() < int(body.get_meta(&"night_flash")):
		return true
	for key: StringName in [&"_wind", &"_telegraph", &"_line"]:
		var value: Variant = body.get(key)
		if value != null and float(value) > 0.0:
			return true
	for key: StringName in [&"_burst_left", &"_gun_left"]:
		var shots: Variant = body.get(key)
		if shots != null and int(shots) > 0:
			return true
	var aim: Variant = body.get(&"_aim_line")
	if aim is MeshInstance3D and (aim as MeshInstance3D).visible:
		return true
	var laser: Variant = body.get(&"_laser")
	if laser is MeshInstance3D and (laser as MeshInstance3D).visible:
		return true
	return false


func mark_flash(body: Node) -> void:
	if body == null:
		return
	body.set_meta(&"night_flash", Time.get_ticks_msec() + int(Config.MUZZLE_FLASH * 1000.0))


func _nvg_dots(body: Node3D) -> void:
	var lamp := body.get_node_or_null("IrLight") as Light3D
	if lamp != null:
		lamp.visible = false
	var on := active() and not room_lit and Catalog.nvg(_kind(body))
	var hold := body.get_node_or_null("NvgDots") as Node3D
	if not on:
		if hold != null:
			hold.visible = false
		return
	if hold == null:
		hold = Node3D.new()
		hold.name = "NvgDots"
		body.add_child(hold)
		var swarm := _kind(body) == &"swarm"
		var y := 0.14 if swarm else 0.52
		var z := -0.16 if swarm else -0.22
		var x := 0.05 if swarm else 0.07
		for index: int in 2:
			var dot := MeshInstance3D.new()
			dot.set_meta(&"night_keep", true)
			var ball := SphereMesh.new()
			ball.radius = Config.NVG_DOT_RADIUS
			ball.height = Config.NVG_DOT_RADIUS * 2.0
			dot.mesh = ball
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Config.NVG_DOT_COLOR
			mat.emission_enabled = true
			mat.emission = Config.NVG_DOT_COLOR
			mat.emission_energy_multiplier = 1.1
			dot.material_override = mat
			dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dot.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			var side := -1.0 if index == 0 else 1.0
			dot.position = Vector3(side * x, y, z)
			hold.add_child(dot)
	hold.visible = true


func _apply_blind(body: Node3D, player: Node3D) -> void:
	if player == null:
		return
	if not _player_beam_on(player, body.global_position) or not _facing_us(body, player):
		return
	var extra := Config.BLIND_NVG if Catalog.nvg(_kind(body)) else Config.BLIND_PLAIN
	_blind[body.get_instance_id()] = extra


func _is_patrol(body: Node) -> bool:
	if body == null or _kind(body) != &"shooter":
		return false
	if Catalog.nvg(_kind(body)):
		return false
	return _flag(body, &"patrol")


## Точки патруля из потока врагов. Только стрелок без ПНВ в тёмном помещении.
func arm_patrol(body: Node3D, rng: RandomNumberGenerator = null) -> void:
	if not active() or room_lit or body == null:
		return
	if _kind(body) != &"shooter" or Catalog.nvg(_kind(body)):
		return
	if _flag(body, &"night_alert"):
		return
	var roll := rng
	if roll == null:
		var flow := get_tree().get_first_node_in_group(&"flow")
		if flow != null and flow.get(&"streams") != null:
			roll = flow.get(&"streams").get(&"enemy")
	if roll == null:
		roll = RandomNumberGenerator.new()
		roll.seed = 1
	var count := roll.randi_range(Config.PATROL_POINTS_MIN, Config.PATROL_POINTS_MAX)
	var pad := Config.ENEMY_RADIUS + 1.4
	var height := body.global_position.y
	var points: Array = []
	var mask: Dictionary = {}
	if SceneContext.current != null and SceneContext.current.room_run != null:
		mask = SceneContext.current.room_run.room_layout().get("mask", { })
	for _i: int in count:
		if not mask.is_empty():
			var keys: Array = mask.keys()
			var cell: Vector2i = keys[roll.randi() % keys.size()]
			points.append(Vector3(float(cell.x) * Config.GRID_STEP, height, float(cell.y) * Config.GRID_STEP))
		else:
			var limit := Config.ARENA_HALF_EXTENT - pad
			points.append(
				Vector3(roll.randf_range(-limit, limit), height, roll.randf_range(-limit, limit))
			)
	_set_flag(body, &"patrol", true)
	body.set(&"patrol_points", points)
	body.set_meta(&"patrol_points", points)
	body.set(&"patrol_i", 0)
	body.set_meta(&"patrol_i", 0)


func _break_patrol(body: Node, player: Node3D) -> void:
	_set_flag(body, &"patrol", false)
	_set_flag(body, &"night_alert", true)
	if player == null:
		return
	var id := body.get_instance_id()
	if not _search.has(id):
		_search[id] = { "pos": player.global_position, "left": Config.SEARCH_TIME }


func _flag(body: Node, key: StringName) -> bool:
	if body.get(key) == true:
		return true
	return body.has_meta(key) and body.get_meta(key) == true


func _set_flag(body: Node, key: StringName, on: bool) -> void:
	body.set_meta(key, on)
	if body.get(key) != null:
		body.set(key, on)


func _walk_patrol(body: CharacterBody3D) -> void:
	var points: Array = []
	if body.get(&"patrol_points") is Array:
		points = body.get(&"patrol_points")
	elif body.has_meta(&"patrol_points"):
		points = body.get_meta(&"patrol_points")
	if points.is_empty():
		body.velocity = Vector3.ZERO
		body.move_and_slide()
		return
	var index := int(body.get(&"patrol_i")) if body.get(&"patrol_i") != null else 0
	if body.has_meta(&"patrol_i"):
		index = int(body.get_meta(&"patrol_i"))
	index = index % points.size()
	var dest: Vector3 = points[index]
	var step := dest - body.global_position
	step.y = 0.0
	if step.length() < 0.45:
		index = (index + 1) % points.size()
		body.set(&"patrol_i", index)
		body.set_meta(&"patrol_i", index)
		dest = points[index]
		step = dest - body.global_position
		step.y = 0.0
	if step.length() > Config.AIM_RAY_EPSILON:
		var direction := step / step.length()
		body.velocity = Vector3(direction.x, 0.0, direction.z) * Config.PATROL_SPEED
		var aim := body.global_position + direction
		aim.y = body.global_position.y
		if body.global_position.distance_squared_to(aim) >= Config.AIM_RAY_EPSILON:
			body.look_at(aim, Vector3.UP)
	else:
		body.velocity = Vector3.ZERO
	body.move_and_slide()
	Steer.unstick(body)
	Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)


func _patrol_light(body: Node3D) -> void:
	if _kind(body) != &"shooter":
		return
	var lamp := body.get_node_or_null("PatrolLamp") as SpotLight3D
	if lamp == null:
		lamp = SpotLight3D.new()
		lamp.name = "PatrolLamp"
		lamp.spot_range = Config.PATROL_RANGE
		lamp.spot_angle = rad_to_deg(Config.PATROL_HALF)
		lamp.light_energy = 1.6
		lamp.shadow_enabled = true
		lamp.shadow_bias = 0.04
		lamp.spot_attenuation = Config.FLASHLIGHT_ATTEN
		lamp.position = Vector3(0.0, 0.35, -0.2)
		body.add_child(lamp)
	lamp.visible = active() and not room_lit and _is_patrol(body)


func _hide_gear(force: bool) -> void:
	if is_instance_valid(_spot):
		_spot.visible = force
	if is_instance_valid(_hot):
		_hot.visible = force
	if is_instance_valid(_glow):
		_glow.visible = force
	if is_instance_valid(_flash):
		_flash.visible = force
	if is_instance_valid(_lamp_mesh):
		_lamp_mesh.visible = force
