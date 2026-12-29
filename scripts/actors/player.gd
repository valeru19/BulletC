## Герой: ходит, целится лучом камеры в пол, получает урон, бьёт и кидает гранату.
## Главная сцена кладёт героя в группу player. Ствол — дочерний узел Weapon из combat/weapons/weapon.gd. Аптечка — player_heal.gd (применение аптечки). Прыжок — player_vault.gd (прыжок через низкое укрытие). extends CharacterBody3D.
## Док: docs/DESIGN_BIBLE.md

extends CharacterBody3D

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
## Подключает run_state.gd (состояние операции).
const RunState := preload("res://scripts/runtime/run_state.gd")
## Подключает weapon.gd (ствол в руках).
const WeaponScript := preload("res://scripts/combat/weapons/weapon.gd")
## Подключает grenade.gd (граната).
const GrenadeScript := preload("res://scripts/combat/grenade.gd")
## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")
## Подключает player_heal.gd (применение аптечки).
const PlayerHeal := preload("res://scripts/actors/player_heal.gd")
## Подключает player_vault.gd (прыжок через низкое укрытие).
const PlayerVault := preload("res://scripts/actors/player_vault.gd")

## Текущее здоровье.
var hp: int = 0
## Пул бронежилета. Снимает входящий урон, пока не кончится. Потолок max_armor().
var armor: int = 0
## Усиленный жилет надет. Потолок брони тогда выше базового.
var armor_heavy: bool = false
## Сколько гранат в кармане.
var grenades: int = 0
## Остаток дрожания прицела после удара.
var _aim_shake: float = 0.0
## Точка на полу под курсором.
var _aim_point: Vector3 = Vector3.ZERO
## Секунды неуязвимости после рывка.
var _iframe: float = 0.0
## Секунды текущего рывка.
var _dodge: float = 0.0
## Скорость текущего рывка.
var _dash_speed: float = 0.0

## Материал тела героя. Меняет цвет при уроне.
var _body_material: StandardMaterial3D
## Модель ствола в руках героя.
var _gun: MeshInstance3D
## Коробка модели ствола. Меняет размер под класс оружия.
var _gun_mesh: BoxMesh
## Материал модели ствола в руках.
var _gun_material: StandardMaterial3D
## Какой ствол сейчас показан в руках.
var _shown_gun: StringName = &""
## Покой ствола в руках.
var _gun_rest: Vector3 = Vector3.ZERO
## Анимация отдачи ствола в руках.
var _gun_tween: Tween
## Пауза до следующего звука шага.
var _step_wait: float = 0.0
## Остаток замаха удара V.
var _melee_left: float = 0.0
## Помощник применения аптечки.
var _heal := PlayerHeal.new()
## Помощник прыжка через низкое укрытие.
var _vault := PlayerVault.new()


## Колесо и клавиша X меняют вид патрона у ствола в руках.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"wheel_ammo") or event.is_echo():
		return
	var step := 1
	if (
		event is InputEventMouseButton
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_UP
	):
		step = -1
	var weapon := get_node_or_null("Weapon")
	if weapon != null and weapon.has_method(&"cycle_wheel"):
		weapon.call(&"cycle_wheel", step)
		get_viewport().set_input_as_handled()


## Собирает тело игрока, ствол и встаёт в группу player.
func _ready() -> void:
	add_to_group(&"player")
	hp = Config.PLAYER_MAX_HP
	armor = 0
	collision_layer = Config.LAYER_PLAYER
	collision_mask = Config.MASK_BODY
	motion_mode = MOTION_MODE_FLOATING
	_build_body()
	var weapon := Node.new()
	weapon.name = "Weapon"
	weapon.set_script(WeaponScript)
	add_child(weapon)


## Крутит замах удара и покачивает ствол в руках.
func _process(delta: float) -> void:
	if not _match_running():
		return
	_aim_at_cursor(delta)


## Ход, кувырок и прицел лучом камеры в пол.
func _physics_process(delta: float) -> void:
	if not _match_running():
		velocity = Vector3.ZERO
		return
	var input := Vector3(
		Input.get_axis(&"move_left", &"move_right"),
		0.0,
		Input.get_axis(&"move_forward", &"move_back"),
	)
	input = input.limit_length(1.0)
	var speed: float = Config.PLAYER_SPEED
	var weapon := get_node_or_null("Weapon") as Node
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null and board.has_method(&"stim_speed"):
		speed *= float(board.call(&"stim_speed"))
	if weapon != null:
		speed *= float(weapon.call(&"walk_scale"))
		if bool(weapon.call("is_reloading")):
			speed *= float(weapon.call(&"move_scale"))
	var night := get_tree().get_first_node_in_group(&"night")
	if night != null:
		speed *= float(night.call(&"move_mult"))
	if _iframe > 0.0:
		_iframe = maxf(0.0, _iframe - delta)
	if _melee_left > 0.0:
		_melee_left = maxf(0.0, _melee_left - delta)
	if _dodge > 0.0:
		_dodge = maxf(0.0, _dodge - delta)
		speed = _dash_speed
	var focus_free := get_viewport().gui_get_focus_owner() == null
	if _heal.busy() and board != null:
		_heal.tick(self, board, delta)
	if (
		focus_free
		and InputMap.has_action(&"heal")
		and Input.is_action_just_pressed(&"heal")
		and board != null
		and not _vault.busy()
	):
		_heal.begin(self, board)
	if (
		focus_free
		and InputMap.has_action(&"vault")
		and Input.is_action_just_pressed(&"vault")
		and board != null
	):
		_vault.try_begin(self, input, board)
	if (
		focus_free and Input.is_action_just_pressed(&"dodge")
		and not _heal.busy()
		and not _vault.busy()
		and board != null and bool(board.call(&"try_dodge"))
	):
		_dodge = dash_time()
		_iframe = _dodge
		_dash_speed = dash_speed()
		speed = _dash_speed
	if weapon != null:
		if InputMap.has_action(&"slot_1") and Input.is_action_just_pressed(&"slot_1"):
			weapon.call("select_slot", 0)
		elif InputMap.has_action(&"slot_2") and Input.is_action_just_pressed(&"slot_2"):
			weapon.call("select_slot", 1)
		elif InputMap.has_action(&"slot_3") and Input.is_action_just_pressed(&"slot_3"):
			weapon.call("select_slot", 2)
		elif InputMap.has_action(&"slot_4") and Input.is_action_just_pressed(&"slot_4"):
			weapon.call("select_slot", 3)
		elif Input.is_action_just_pressed(&"switch_weapon"):
			weapon.call("toggle_weapon")
		elif InputMap.has_action(&"fire_mode") and Input.is_action_just_pressed(&"fire_mode"):
			weapon.call(&"toggle_fire_mode")
	if (
		focus_free
		and not _vault.busy()
		and InputMap.has_action(&"melee")
		and Input.is_action_just_pressed(&"melee")
	):
		_punch()
	if (
		focus_free
		and not _vault.busy()
		and InputMap.has_action(&"throw")
		and Input.is_action_just_pressed(&"throw")
	):
		_throw()
	if weapon != null:
		_show_carried_weapon(weapon)
	# Магнит добычи работает только в бою, когда доска операции на месте.
	if Input.is_action_just_pressed(&"magnet") and _in_fight() and board != null:
		var aim := _aim_point
		if aim == Vector3.ZERO:
			aim = global_position + (-global_transform.basis.z) * 8.0
		board.call(&"use_gadget", global_position, aim)
	var move := Vector3(input.x, 0.0, input.z)
	if _dodge > 0.0 and move.length_squared() < 0.01:
		move = -global_transform.basis.z
		move.y = 0.0
		if move.length_squared() > 0.01:
			move = move.normalized()
	if _vault.busy():
		_vault.tick(self, delta)
		move = Vector3.ZERO
		velocity = Vector3.ZERO
	else:
		velocity = move * speed
		move_and_slide()
	_vault.paint_hints(self, input)
	_tick_fog()
	if night != null and _dodge <= 0.0:
		var running := move.length() > 0.5 and speed >= Config.PLAYER_SPEED * 0.85
		night.call(&"hear_run", self, running)
	if move.length_squared() > 0.04 and RunState.is_running(get_tree()):
		_step_wait -= delta
		if _step_wait <= 0.0:
			_step_wait = 0.38
			var sound := get_tree().get_first_node_in_group(&"sound")
			if sound != null:
				sound.call(&"step")
	Steer.keep_height(self, Config.PLAYER_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
	global_position = Steer.inside(global_position, Config.PLAYER_RADIUS)
	_paint_commitment(weapon != null and bool(weapon.call("is_reloading")))


## Удар V перед собой. Повтор не раньше, чем кончится замах.
func _punch() -> void:
	if _melee_left > 0.0 or hp <= 0 or _vault.busy():
		return
	_melee_left = Config.PLAYER_MELEE_WAIT
	swing_gun()
	var facing := -global_transform.basis.z
	facing.y = 0.0
	if facing.length_squared() < 0.01:
		facing = Vector3.FORWARD
	else:
		facing = facing.normalized()
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node3D
		if enemy == null:
			continue
		var offset := enemy.global_position - global_position
		offset.y = 0.0
		if offset.length() > Config.PLAYER_MELEE_REACH or offset.length_squared() < 0.01:
			continue
		if facing.dot(offset.normalized()) < 0.15:
			continue
		if enemy.has_method(&"hurt"):
			enemy.call(&"hurt", Config.PLAYER_MELEE, &"blast", offset)
		elif enemy.has_method(&"take_damage"):
			enemy.call(&"take_damage", Config.PLAYER_MELEE)


## Бросает гранату, если она есть.
func _throw() -> void:
	if grenades <= 0 or hp <= 0 or get_tree().current_scene == null:
		return
	grenades -= 1
	var aim := _aim_point
	if aim == Vector3.ZERO:
		aim = global_position + (-global_transform.basis.z) * 8.0
	var shell := Node3D.new()
	shell.set_script(GrenadeScript)
	get_tree().current_scene.add_child(shell)
	shell.set_meta(&"from_player", true)
	shell.set_meta(&"blast_kind", &"grenade")
	shell.call(
		&"launch",
		global_position + Vector3(0.0, 1.1, 0.0),
		aim,
		Config.PLAYER_GRENADE_DAMAGE,
		Config.BLAST_RADIUS,
		Config.PLAYER_GRENADE_COVER,
	)


## Входящий урон. Сначала пул бронежилета, остаток в здоровье.
func take_damage(amount: int, source_name: String = "арена", ranked: bool = true) -> void:
	if hp <= 0 or _iframe > 0.0:
		return
	var rules := get_tree().get_first_node_in_group(&"flow")
	if (
		source_name != "плита" and source_name != "лужа"
		and source_name != "обломок" and source_name != "свой взрыв"
	):
		if rules != null:
			var mult := float(rules.call(&"damage_mult")) if ranked else float(
				rules.call(&"hard_damage_mult")
			)
			amount = maxi(1, int(round(float(amount) * mult)))
	var night := get_tree().get_first_node_in_group(&"night")
	var split: Vector2i = Config.split_player_hit(amount, armor)
	armor = split.y
	hp -= split.x
	if night != null:
		night.call(&"interrupt_charge")
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		hud.call("pulse_damage")
	add_aim_shake(Config.SUPPRESS_SHAKE)
	if hp > 0:
		return
	hp = 0
	_vault.restore(self)
	var weapon := get_node_or_null("Weapon")
	if weapon != null:
		weapon.call(&"abort_arm")
	if SceneContext.current != null and SceneContext.current.host != null:
		var object_n := 1
		var room_n := 1
		if rules != null:
			object_n = int(rules.get("floor_index")) + 1
			room_n = int(rules.get("node_id")) + 1
		SceneContext.current.host.end_game(
			false,
			Text.fail_reason(object_n, room_n, Text.source_label(source_name)),
		)


## Сколько замаха удара ещё осталось, для дуги на экране.
func melee_ratio() -> float:
	if Config.PLAYER_MELEE_WAIT <= 0.0:
		return 0.0
	return clampf(_melee_left / Config.PLAYER_MELEE_WAIT, 0.0, 1.0)


## Зарядка рывка: 1 — готов, 0 — только что рванул.
func dodge_ratio() -> float:
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board == null or Config.DODGE_COOLDOWN <= 0.0:
		return 1.0
	var left := float(board.get(&"dodge_left"))
	var span := Config.DODGE_COOLDOWN
	if board.has_method(&"dodge_span"):
		span = maxf(0.05, float(board.call(&"dodge_span")))
	return 1.0 - clampf(left / span, 0.0, 1.0)


## Скорость рывка. На перезарядке ствола множитель из config.gd.
func dash_speed() -> float:
	var scale := _dash_reload_scale()
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null and board.has_method(&"stim_speed"):
		scale *= float(board.call(&"stim_speed"))
	return Config.DODGE_SPEED * scale


## Длительность рывка. На перезарядке ствола множитель из config.gd.
func dash_time() -> float:
	return Config.DODGE_IFRAME * _dash_reload_scale()


## Множитель рывка: на перезарядке ствола короче и медленнее, иначе единица.
func _dash_reload_scale() -> float:
	var weapon := get_node_or_null("Weapon")
	if weapon != null and bool(weapon.call(&"is_reloading")):
		return Config.DODGE_RELOAD_SCALE
	return 1.0


## Лечит и не поднимает здоровье выше потолка.
func heal(amount: int) -> void:
	hp = mini(max_hp(), hp + amount)


## Кладёт броню до потолка. Возвращает, сколько реально добавилось.
func add_armor(amount: int, cap: int = -1) -> int:
	var limit := max_armor() if cap < 0 else mini(cap, max_armor())
	var before := armor
	armor = mini(limit, armor + maxi(0, amount))
	return armor - before


## Потолок текущего жилета: базовый или усиленный, числа в config.gd.
func max_armor() -> int:
	return Config.PLAYER_ARMOR_HEAVY if armor_heavy else Config.PLAYER_ARMOR_MAX


## Усиленный жилет уже надет.
func has_heavy_armor() -> bool:
	return armor_heavy


## Надевает усиленный жилет и восполняет пул до его потолка. Повторно нельзя.
func wear_heavy_armor() -> bool:
	if armor_heavy:
		return false
	armor_heavy = true
	armor = Config.PLAYER_ARMOR_HEAVY
	return true


## Идёт применение аптечки (ствол и рывок смотрят сюда).
func healing() -> bool:
	return _heal.busy()


## Идёт прыжок через укрытие: ствол, удар и уклонение ждут приземления.
func vaulting() -> bool:
	return _vault.busy()


## Позиция героя для сейва: в прыжке — точка старта.
func vault_save_pos() -> Vector3:
	return _vault.save_pos(self)


## Снимает прыжок: столкновение с укрытием и дуга модели.
func reset_vault() -> void:
	_vault.restore(self)


## Укрытие сломали во время прыжка: снимает исключение столкновения.
func on_cover_gone(cover: Node) -> void:
	_vault.on_cover_gone(self, cover)


## Затемнение неоткрытых комнат: room_run.fog.tick, если помещение его держит.
func _tick_fog() -> void:
	if SceneContext.current == null or SceneContext.current.room_run == null:
		return
	var run: Variant = SceneContext.current.room_run
	if run.get(&"fog") != null:
		run.fog.tick(self)


## Потолок здоровья.
func max_hp() -> int:
	return Config.PLAYER_MAX_HP


## Обрезает текущее здоровье потолком.
func clamp_to_max() -> void:
	hp = mini(hp, max_hp())


## Сейчас помещение зачистки, а не меню и не карта.
func _in_fight() -> bool:
	var flow := get_tree().get_first_node_in_group(&"flow")
	return flow != null and bool(flow.call(&"fighting"))


## Добавляет дрожание прицела после удара.
func add_aim_shake(amount: float) -> void:
	_aim_shake = maxf(_aim_shake, amount)


## Забег идёт, ввод хода имеет смысл.
func _match_running() -> bool:
	return RunState.is_running(get_tree())


## Кладёт прицел на пол под курсором.
func _aim_at_cursor(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var origin: Vector3 = camera.project_ray_origin(mouse)
	var ray: Vector3 = camera.project_ray_normal(mouse)
	if absf(ray.y) < Config.AIM_RAY_EPSILON:
		return
	var flight_time: float = (Config.AIM_PLANE_Y - origin.y) / ray.y
	if flight_time < 0.0:
		return
	var hit: Vector3 = origin + ray * flight_time
	_aim_point = Vector3(hit.x, 0.0, hit.z)
	var flat := Vector3(hit.x, global_position.y, hit.z)
	if _aim_shake > 0.0:
		flat += Vector3(
			randf_range(-_aim_shake, _aim_shake),
			0.0,
			randf_range(-_aim_shake, _aim_shake),
		)
		_aim_shake = move_toward(_aim_shake, 0.0, delta * 2.0)
	var aim_min := Config.AIM_MIN_DISTANCE * Config.AIM_MIN_DISTANCE
	if global_position.distance_squared_to(flat) < aim_min:
		return
	var rate := 22.0
	var kick := 0.0
	var weapon := get_node_or_null("Weapon") as Node
	if weapon != null and weapon.has_method(&"turn_rate"):
		rate = float(weapon.call(&"turn_rate"))
		kick = float(weapon.call(&"recoil_yaw"))
	var before := rotation.y
	look_at(flat, Vector3.UP)
	rotation.y = rotate_toward(before, rotation.y + kick, rate * delta)


## Красит игрока на время кувырка и перезарядки.
func _paint_commitment(reloading: bool) -> void:
	if _body_material == null:
		return
	var color: Color = Config.PLAYER_RELOAD_COLOR if reloading else Config.PLAYER_COLOR
	_body_material.albedo_color = color
	_body_material.emission = color


## Собирает капсулу и ствол в руках.
func _build_body() -> void:
	var shape_node := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = Config.PLAYER_RADIUS
	shape.height = Config.PLAYER_HEIGHT
	shape_node.shape = shape
	add_child(shape_node)

	var material := _cyan_material()
	_body_material = material
	var mesh_node := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = Config.PLAYER_RADIUS
	mesh.height = Config.PLAYER_HEIGHT
	mesh_node.mesh = mesh
	mesh_node.material_override = material
	add_child(mesh_node)

	var nose := MeshInstance3D.new()
	var nose_mesh := BoxMesh.new()
	nose_mesh.size = Config.PLAYER_NOSE_SIZE
	nose.mesh = nose_mesh
	nose.material_override = material
	nose.position = Vector3(0.0, 0.0, -Config.PLAYER_NOSE_OFFSET)
	add_child(nose)

	_gun_mesh = BoxMesh.new()
	_gun_mesh.size = Vector3(0.08, 0.08, 0.9)
	_gun_material = StandardMaterial3D.new()
	_gun_material.albedo_color = Config.RIFLE_COLOR
	_gun_material.emission_enabled = true
	_gun_material.emission = Config.RIFLE_COLOR
	_gun_material.emission_energy_multiplier = Config.PLAYER_EMISSION_ENERGY
	_gun = MeshInstance3D.new()
	_gun.mesh = _gun_mesh
	_gun.material_override = _gun_material
	_gun.position = Vector3(0.28, 0.2, -0.95)
	_gun_rest = _gun.position
	add_child(_gun)


## Дёргает ствол назад-вверх и сразу вперёд на ударе V.
func kick_gun(distance: float, time: float) -> void:
	if _gun == null or distance <= 0.0:
		return
	if _gun_tween != null:
		_gun_tween.kill()
	_gun.position = _gun_rest
	_gun.rotation = Vector3.ZERO
	_gun_tween = create_tween()
	_gun_tween.tween_property(
		_gun,
		"position",
		_gun_rest + Vector3(0.0, 0.0, distance),
		maxf(time * 0.35, 0.01),
	)
	_gun_tween.tween_property(_gun, "position", _gun_rest, maxf(time * 0.65, 0.01))


## Замах стволом, который сейчас в руках: назад-вверх, потом удар вперёд.
func swing_gun() -> void:
	if _gun == null:
		return
	if _gun_tween != null:
		_gun_tween.kill()
	_gun.position = _gun_rest
	_gun.rotation = Vector3.ZERO
	var cock := Config.PLAYER_MELEE_WAIT * 0.16
	var strike := Config.PLAYER_MELEE_WAIT * 0.28
	var back := Config.PLAYER_MELEE_WAIT * 0.32
	var raised := _gun_rest + Vector3(-0.22, 0.42, 0.35)
	var hit := _gun_rest + Vector3(0.18, -0.08, -0.62)
	_gun_tween = create_tween()
	_gun_tween.tween_property(_gun, "position", raised, cock)
	_gun_tween.parallel().tween_property(_gun, "rotation", Vector3(-0.9, 0.35, 0.55), cock)
	_gun_tween.tween_property(_gun, "position", hit, strike)
	_gun_tween.parallel().tween_property(_gun, "rotation", Vector3(0.95, -0.2, -0.4), strike)
	_gun_tween.tween_property(_gun, "position", _gun_rest, back)
	_gun_tween.parallel().tween_property(_gun, "rotation", Vector3.ZERO, back)


## Меняет размер и цвет ствола в руках под то, что выбрано.
func _show_carried_weapon(weapon: Node) -> void:
	if _gun_mesh == null or _gun_material == null:
		return
	var id := StringName(weapon.call(&"active_gun"))
	if id == _shown_gun:
		return
	_shown_gun = id
	_gun_mesh.size = weapon.call(&"gun_size") as Vector3
	var color: Color = weapon.call(&"gun_color") as Color
	_gun_material.albedo_color = color
	_gun_material.emission = color


## Базовый светящийся материал тела игрока.
func _cyan_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Config.PLAYER_COLOR
	material.emission_enabled = true
	material.emission = Config.PLAYER_COLOR
	material.emission_energy_multiplier = Config.PLAYER_EMISSION_ENERGY
	return material
