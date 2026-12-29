## Пуля в полёте: летит, бьёт тела и укрытия, затем возвращается в склад.
## extends CharacterBody3D. Тело выдаёт pool.gd (склад пуль); урон считает harm.gd (формула удара).
## Док: docs/WEAPONS.md › 4. Как пуля бьёт врага; docs/DESIGN_BIBLE.md › 4. Патроны
extends CharacterBody3D

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает harm.gd (расчёт урона).
const Harm := preload("res://scripts/combat/harm.gd")
## Подключает weapon_attachments.gd.
const Attach := preload("res://scripts/combat/weapons/weapon_attachments.gd")
## Подключает tension.gd (напряжение помещения).
const Tension := preload("res://scripts/world/tension.gd")

## Куда летит пуля в плоскости пола.
var direction: Vector3 = Vector3.FORWARD
## Бронебойная пуля игрока: может пробить тело и отскочить от твёрдого укрытия.
var is_ap: bool = true
## Урон этой пули до падения по дистанции.
var damage: int = 1
## Пуля героя, а не врага.
var from_player: bool = true
## Дробина дробовика: не пробивает и не рикошетит.
var is_pellet: bool = false
## Ствол, с которого вылетела пуля игрока. Нужен карточке relics.gd.
var _gun: StringName = &"rifle"

## Сколько секунд пуля уже в полёте.
var _age: float = 0.0
## Скорость полёта этой пули.
var _speed: float = 0.0
## Сколько рикошетов уже было в этом полёте.
var _ricochets: int = 0
## Тела, которые эта пуля уже ударила в этом полёте.
var _hit_ids: Array[int] = []
## Материал сетки пули: цвет зависит от стороны и вида патрона.
var _material: StandardMaterial3D
## След за бронебойной пулей. Снимается при возврате в склад.
var _tracer: MeshInstance3D
## Склад, куда пуля возвращается после полёта.
var pool: Node = null
## Полёт закончен: пулю нужно вернуть в склад.
var _spent: bool = false
## Герой, рядом с которым чужая пуля трясёт прицел.
var _player_node: Node3D
## Пауза до следующей тряски прицела от близкой чужой пули.
var _suppress_left: float = 0.0
## Тела, которые пуля в этом полёте больше не задевает.
var _exceptions: Array[CollisionObject3D] = []


## Ставит слой, маску и сетку новой пули. Сам выстрел делает launch (пуск пули).
func _ready() -> void:
	collision_layer = Config.LAYER_PLAYER_BULLET
	collision_mask = Config.MASK_PLAYER_BULLET
	motion_mode = MOTION_MODE_FLOATING
	_speed = Config.BULLET_SPEED
	_build_body()


## Сбрасывает возраст, пробития и исключения и пускает это тело заново.
func launch(
	travel_direction: Vector3,
	origin: Vector3,
	armor_piercing: bool,
	bullet_damage: int,
	from_player_bullet: bool = true,
	bullet_speed: float = -1.0,
	pellet: bool = false,
) -> void:
	_spent = false
	_age = 0.0
	_ricochets = 0
	_hit_ids.clear()
	velocity = Vector3.ZERO
	_clear_exceptions()
	_clear_tracer()
	visible = true
	_set_shape_enabled(true)
	direction = travel_direction
	global_position = origin
	from_player = from_player_bullet
	is_pellet = pellet
	if from_player:
		var weapon := get_tree().get_first_node_in_group(&"weapon")
		if weapon != null:
			_gun = StringName(weapon.call(&"active_gun"))
	is_ap = armor_piercing and from_player
	damage = bullet_damage
	var letter := "r"
	if from_player:
		var weapon := get_tree().get_first_node_in_group(&"weapon")
		if weapon != null and weapon.has_meta(&"round_letter"):
			letter = String(weapon.get_meta(&"round_letter"))
		var card := Relics.slot(_gun)
		set_meta(&"card_pierce", int(card.get("pierce", 0)) if letter == "a" else -1)
		set_meta(&"card_bounce", letter == "a" and int(card.get("ricochet", 0)) > 0)
	else:
		set_meta(&"card_pierce", -1)
		set_meta(&"card_bounce", false)
	set_meta(&"round_kind", letter)
	set_meta(&"incendiary", letter == "f")
	set_meta(&"born", origin)
	_speed = Config.BULLET_SPEED if bullet_speed < 0.0 else bullet_speed
	if from_player:
		collision_layer = Config.LAYER_PLAYER_BULLET
		collision_mask = Config.MASK_PLAYER_BULLET
	else:
		collision_layer = Config.LAYER_ENEMY_BULLET
		collision_mask = Config.MASK_ENEMY_BULLET
	var color: Color = Config.ENEMY_BULLET_COLOR
	if from_player:
		color = Config.BULLET_COLOR if is_ap else Config.RAW_BULLET_COLOR
	if _material != null:
		_material.albedo_color = color
		_material.emission = color
	var mesh := get_child(1) as MeshInstance3D
	if mesh != null:
		var pellet_scale := 0.45 if is_pellet else 1.0
		mesh.scale = Vector3(pellet_scale, pellet_scale, pellet_scale)
	if is_ap:
		_build_tracer()
	_face_direction()


## Двигает пулю, пока она не потрачена. Чужая пуля стоит, пока бой на паузе.
func _physics_process(delta: float) -> void:
	if not from_player and Tension.paused(get_tree()):
		return
	if pool != null:
		pool.call("mark_resolving", self)
	var release_now: bool = _fly(delta)
	if pool != null:
		pool.call("clear_resolving", self)
	if release_now:
		_release()


## Шаг полёта: столкновение, луч если физика не поймала тело, высота над полом.
func _fly(delta: float) -> bool:
	_age += delta
	if _age >= Config.BULLET_LIFETIME:
		return true
	var motion: Vector3 = direction * _speed * delta
	for _step: int in Config.BULLET_HIT_STEPS:
		if motion.length_squared() < Config.AIM_RAY_EPSILON:
			break
		var from := global_position
		var hit := move_and_collide(motion)
		if hit == null:
			if _ray_hit(from, motion):
				return _spent
			break
		if not _resolve_hit(hit):
			return _spent
		if _spent:
			return true
		motion = hit.get_remainder()
	global_position.y = Config.BULLET_HEIGHT
	_face_direction()
	if not from_player:
		_suppress_near_player()
	return _spent


## Луч вдоль шага, если move_and_collide не поймал тело.
func _ray_hit(from: Vector3, motion: Vector3) -> bool:
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var finish := from + motion
	var params := PhysicsRayQueryParameters3D.create(from, finish)
	params.collision_mask = collision_mask
	params.exclude = [get_rid()]
	var col: Dictionary = world.direct_space_state.intersect_ray(params)
	if col.is_empty():
		return false
	var body: Variant = col.get("collider")
	if body == null:
		return false
	if from_player and _is_layer(body, Config.LAYER_ENEMY):
		_damage_once(body)
		_except(body)
		if is_pellet or not is_ap:
			_spend()
		return _spent
	if not from_player and _is_layer(body, Config.LAYER_PLAYER):
		_damage_once(body)
		_spend()
		return true
	if _is_layer(body, Config.LAYER_COVER):
		return not _hit_cover(body)
	_spend()
	return true


## Решает попадание: враг, герой, укрытие, рикошет от стены или остановка.
func _resolve_hit(hit: KinematicCollision3D) -> bool:
	var body := hit.get_collider()
	if from_player and _is_layer(body, Config.LAYER_ENEMY):
		_damage_once(body)
		_except(body)
		if is_pellet or not is_ap:
			_spend()
			return false
		return true
	if not from_player and _is_layer(body, Config.LAYER_PLAYER):
		_damage_once(body)
		_spend()
		return false
	if _is_layer(body, Config.LAYER_COVER):
		return _hit_cover(body)
	# Бронебойная пуля игрока рикошетит от стены, пока не исчерпан лимит.
	if from_player and is_ap and not is_pellet and _ricochets < _ricochet_limit() and not _spent:
		_bounce(hit.get_normal())
		_ricochet_fx(hit.get_position())
		return false
	_mark_wall(hit.get_position(), hit.get_normal())
	_spend()
	return false


## Одно тело получает урон один раз за этот полёт. Дальше зовёт hurt, absorb_hit или take_damage.
func _damage_once(body: Object) -> void:
	if not body is Node:
		return
	var target := body as Node
	var id: int = target.get_instance_id()
	if _hit_ids.has(id):
		return
	_hit_ids.append(id)
	if "killed_by_ap" in target:
		target.set("killed_by_ap", from_player and is_ap)
	var letter := String(get_meta(&"round_kind", "r"))
	if from_player:
		target.set_meta(&"hit_raw", letter == "r")
	var before: int = int(target.get("hp"))
	var head := false
	if from_player:
		damage = _fallen(damage)
		head = _is_head(target)
	var body_tone := _body_tone(target)
	var kind: StringName = &"fmj"
	if letter == "a" or is_ap:
		kind = &"ap"
	elif letter == "f":
		kind = &"fmj"
	if target.has_method(&"hurt"):
		target.call(&"hurt", damage, kind, direction, head)
	elif target.has_method(&"absorb_hit"):
		target.call("absorb_hit", damage, direction, _ricochets, is_ap, head)
	elif target.is_in_group(&"player") and not from_player:
		target.call("take_damage", damage, "пуля врага")
	else:
		target.call("take_damage", damage)
	var after: int = int(target.get("hp"))
	# Обычный патрон отбрасывает живое тело; зажигательный поджигает, если цель ещё жива.
	if from_player and letter == "r" and target.has_method(&"apply_raw_hit") and after > 0:
		target.call("apply_raw_hit", global_position)
	if from_player and letter == "f" and is_instance_valid(target) and int(target.get(&"hp")) > 0:
		Harm.ignite(target)
	_feel_hit(target, before, after, head, body_tone)
	# После лимита пробитий бронебойная пуля гаснет.
	if from_player and is_ap and _hit_ids.size() >= _pierce_limit():
		_spend()
	if after == before:
		return
	var victim: StringName = &"player"
	if not target.is_in_group(&"player"):
		victim = StringName(target.get("kind"))
	var source: StringName = &"player_bullet" if from_player else &"enemy_bullet"
	var place: Vector3 = target.global_position if victim == &"player" else global_position
	_emit_hit(victim, source, place, damage)


## Попадание в верх капсулы. Множитель головы считает Harm.strike (итог удара) после брони.
func _is_head(target: Node) -> bool:
	if not bool(Relics.slot(_gun).get("head", false)):
		return false
	if not target is Node3D:
		return false
	var body := target as Node3D
	var height := 1.4
	var shape_node := body.get_node_or_null("CollisionShape3D")
	if shape_node is CollisionShape3D:
		var capsule := (shape_node as CollisionShape3D).shape as CapsuleShape3D
		if capsule != null:
			height = capsule.height
	return global_position.y >= body.global_position.y + height * 0.2


## Урон после падения по дистанции от точки выстрела и множителя ближней дистанции карточки.
func _fallen(amount: int) -> int:
	var prof := Relics.slot(_gun)
	var start := float(prof.get("falloff_start", 9999.0))
	if from_player:
		var weapon := get_tree().get_first_node_in_group(&"weapon")
		if weapon != null:
			start = Attach.falloff_start(weapon, _gun, start)
	var end_at := float(prof.get("falloff_end", start))
	var floor_mult := float(prof.get("falloff_min", 1.0))
	var born: Variant = get_meta(&"born", global_position)
	var origin := global_position
	if born is Vector3:
		origin = born
	var distance := global_position.distance_to(origin)
	var scaled := float(amount) * Harm.falloff(distance, start, end_at, floor_mult)
	var close_at := float(prof.get("close_range", 0.0))
	if close_at > 0.0 and distance < close_at:
		scaled *= float(prof.get("close_mult", 1.0))
	return maxi(1, int(round(scaled)))


## Разворачивает полёт от нормали стены или твёрдого укрытия и сдвигает пулю от поверхности.
func _bounce(normal: Vector3) -> void:
	direction = direction.bounce(normal)
	direction.y = 0.0
	if direction.length_squared() < Config.AIM_RAY_EPSILON:
		_spend()
		return
	direction = direction.normalized()
	_ricochets += 1
	global_position += normal * Config.RICOCHET_NUDGE
	global_position.y = Config.BULLET_HEIGHT
	_face_direction()


## Тело стоит на этом слое коллизии.
func _is_layer(body: Object, layer: int) -> bool:
	if not body is CollisionObject3D:
		return false
	return ((body as CollisionObject3D).collision_layer & layer) != 0


## Поворачивает сетку пули по направлению полёта.
func _face_direction() -> void:
	if direction.length_squared() < Config.AIM_RAY_EPSILON:
		return
	var aim := global_position + direction
	aim.y = global_position.y
	if global_position.distance_squared_to(aim) < Config.AIM_RAY_EPSILON:
		return
	look_at(aim, Vector3.UP)


## Собирает сферу столкновения и светящуюся сетку пули.
func _build_body() -> void:
	var shape_node := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = Config.BULLET_RADIUS
	shape_node.shape = shape
	add_child(shape_node)

	var mesh_node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = Config.BULLET_RADIUS
	mesh.height = Config.BULLET_RADIUS * 2.0
	mesh_node.mesh = mesh
	_material = StandardMaterial3D.new()
	_material.albedo_color = Config.BULLET_COLOR
	_material.emission_enabled = true
	_material.emission = Config.BULLET_COLOR
	_material.emission_energy_multiplier = Config.BULLET_EMISSION_ENERGY
	mesh_node.material_override = _material
	add_child(mesh_node)


## Собирает след за бронебойной пулей.
func _build_tracer() -> void:
	_tracer = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(Config.TRACER_THICKNESS, Config.TRACER_THICKNESS, Config.TRACER_LENGTH)
	_tracer.mesh = mesh
	_tracer.material_override = _material
	_tracer.position = Vector3(0.0, 0.0, Config.TRACER_LENGTH * 0.5)
	add_child(_tracer)


## Снимает след, когда пуля снова уходит в полёт из склада.
func _clear_tracer() -> void:
	if _tracer == null:
		return
	_tracer.free()
	_tracer = null


## Это тело пуля больше не задевает в этом полёте.
func _except(body: Object) -> void:
	var collider := body as CollisionObject3D
	if collider == null:
		return
	add_collision_exception_with(collider)
	if not _exceptions.has(collider):
		_exceptions.append(collider)


## Перед новым выстрелом список пробитых тел пуст.
func _clear_exceptions() -> void:
	for collider in _exceptions:
		if is_instance_valid(collider):
			remove_collision_exception_with(collider)
	_exceptions.clear()


## Включает форму в полёте и выключает, когда пуля лежит в складе.
func _set_shape_enabled(enabled: bool) -> void:
	for child in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = not enabled


## Помечает, что полёт закончен.
func _spend() -> void:
	_spent = true


## Отдаёт тело обратно в склад или удаляет узел, если склада нет.
func _release() -> void:
	if pool != null:
		pool.call("release", self)
		return
	queue_free()


## Сообщает шине о попадании, если здоровье цели изменилось.
func _emit_hit(victim: StringName, source: StringName, place: Vector3, amount: int) -> void:
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.emit_signal(&"entity_hit", victim, source, place, amount)


## Укрытие получает урон. Дерево бронебойная проходит, бетон и металл отбивают или останавливают.
func _hit_cover(body: Object) -> bool:
	if not body is Node:
		_spend()
		return false
	var cover := body as Node
	if cover.is_in_group(&"hazards"):
		if StringName(str(cover.get("kind"))) == &"gas":
			_surface_kind(&"gas", global_position)
		if cover.has_method(&"take_damage"):
			cover.call(&"take_damage", 1)
		_spend()
		return false
	if _overfly_low(cover):
		_except(body)
		return true
	var pierces: bool = cover.get(&"ap_pierces") == true
	var pierced: bool = is_ap and not is_pellet and pierces
	var chipped := _chip_cover(cover)
	if not is_instance_valid(cover):
		_spend()
		return false
	if pierced:
		if not chipped:
			_surface(cover, false)
		_except(body)
		return true
	# Если укрытие не пробито, бронебойная пуля отскакивает от него.
	if is_ap and not is_pellet and _ricochets < _ricochet_limit():
		var away: Vector3 = global_position - cover.global_position
		away.y = 0.0
		if away.length_squared() < Config.AIM_RAY_EPSILON:
			away = Vector3.FORWARD
		else:
			away = away.normalized()
		_bounce(away)
		_ricochet_fx(cover.global_position)
		if not chipped:
			_surface(cover, true)
		return false
	if not chipped:
		_surface(cover, false)
	_spend()
	return false


## Низкое укрытие: поверх у стрелка, блок если цель близко за ним, иначе поверх если цель дальше.
func _overfly_low(cover: Node) -> bool:
	if not cover is Node3D:
		return false
	if cover.get(&"explosive") == true:
		return false
	if not cover.has_method(&"is_low_cover") or not bool(cover.call(&"is_low_cover")):
		return false
	var born: Vector3 = get_meta(&"born", global_position)
	var at := (cover as Node3D).global_position
	if _xz(born, at) <= Config.LOW_COVER_REACH + 0.02:
		return true
	var close := false
	var far := false
	for target: Node3D in _protect_bodies():
		if not _behind_cover(cover as Node3D, target):
			continue
		if _xz(target.global_position, at) <= Config.LOW_COVER_PROTECT + 0.02:
			close = true
		else:
			far = true
	if close:
		return false
	return far


## Живые тела, которых низкое укрытие может закрыть: враги для пули героя, герой для чужой.
func _protect_bodies() -> Array[Node3D]:
	var out: Array[Node3D] = []
	var group := &"enemies" if from_player else &"player"
	for node in get_tree().get_nodes_in_group(group):
		if not (node is Node3D):
			continue
		var body := node as Node3D
		var hp: Variant = body.get(&"hp")
		if hp is int and int(hp) <= 0:
			continue
		out.append(body)
	return out


## Цель стоит за укрытием по линии от точки выстрела и смотрит туда же, куда летит пуля.
func _behind_cover(cover: Node3D, target: Node3D) -> bool:
	var born: Vector3 = get_meta(&"born", global_position)
	var c := cover.global_position
	var t := target.global_position
	born.y = 0.0
	c.y = 0.0
	t.y = 0.0
	var to_cover := c - born
	var past := t - c
	if (
		to_cover.length_squared() < Config.AIM_RAY_EPSILON
		or past.length_squared() < Config.AIM_RAY_EPSILON
	):
		return false
	if to_cover.dot(past) <= 0.0:
		return false
	var along := direction
	along.y = 0.0
	if along.length_squared() < Config.AIM_RAY_EPSILON:
		return true
	return along.normalized().dot(past.normalized()) > 0.15


## Расстояние между двумя точками в плоскости пола.
func _xz(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Снимает прочность укрытия. Зажигательный по пластине укрытия прочность не трогает.
func _chip_cover(cover: Node) -> bool:
	if not cover.has_method(&"take_damage"):
		return false
	var hp_now: Variant = cover.get(&"hp")
	if not hp_now is int:
		return false
	var hit := damage
	if from_player:
		hit = _fallen(damage)
	var letter := String(get_meta(&"round_kind", "r"))
	if letter == "f" and StringName(cover.get(&"plate_kind")) != &"":
		return false
	cover.call(&"take_damage", hit)
	if is_instance_valid(cover):
		var left: Variant = cover.get(&"hp")
		if left is int and int(left) != int(hp_now):
			var place := global_position
			if cover is Node3D:
				place = (cover as Node3D).global_position
			var source := &"player_bullet" if from_player else &"enemy_bullet"
			_emit_hit(&"cover", source, place, hit)
	return true


## Сколько тел эта бронебойная пуля ещё может пробить. Число берёт из карточки или config.gd плюс бонус ствола.
func _pierce_limit() -> int:
	var bonus := 0
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null:
		bonus = int(weapon.get("pierce_bonus"))
	if has_meta(&"card_pierce") and int(get_meta(&"card_pierce")) >= 0:
		return int(get_meta(&"card_pierce")) + bonus
	return Config.AP_PIERCE_LIMIT + bonus


## Сколько рикошетов этой пуле ещё можно. Без поля ricochet у карточки рикошета нет.
func _ricochet_limit() -> int:
	var bonus := 0
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null:
		bonus = int(weapon.get("ricochet_bonus"))
	if has_meta(&"card_bounce"):
		if not bool(get_meta(&"card_bounce")):
			return 0
		return 1 + bonus
	return Config.AP_MAX_RICOCHETS + bonus


## Искра и звук рикошета в точке отскока.
func _ricochet_fx(place: Vector3) -> void:
	var effects := get_tree().get_first_node_in_group(&"effects")
	if effects != null:
		effects.call("mark_wall", place, Vector3.UP)
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		if sound.has_method(&"ricochet_at"):
			sound.call(&"ricochet_at", place)
		else:
			sound.call(&"ricochet")


## След и звук на стене, которая остановила пулю.
func _mark_wall(place: Vector3, normal: Vector3) -> void:
	var effects := get_tree().get_first_node_in_group(&"effects")
	if effects != null:
		effects.call("mark_wall", place, normal)
		if effects.has_method(&"impact"):
			effects.call(&"impact", place, &"concrete")
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null and sound.has_method(&"material_at"):
		sound.call(&"material_at", &"concrete", place)
	elif sound != null and sound.has_method(&"material"):
		sound.call(&"material", &"concrete")


## Вспышка, метка панели, звук и толчок тела после попадания пули героя.
func _feel_hit(
	target: Node,
	before: int,
	after: int,
	head: bool = false,
	body_tone: StringName = &"flesh",
) -> void:
	if not from_player or target.is_in_group(&"player"):
		return
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null:
		weapon.set_meta(&"scoring_gun", _gun)
	if after == before and target.has_method(&"absorb_hit"):
		var soak := body_tone if body_tone == &"armor" or body_tone == &"shield" else &"block"
		_surface_kind(soak, global_position)
		return
	if after == before:
		return
	var blocked: bool = target.get_meta(&"blocked", false) == true
	if blocked:
		target.remove_meta(&"blocked")
	target.set_meta(&"flash_until", Time.get_ticks_msec() + int(Config.HIT_FLASH_TIME * 1000.0))
	target.set_meta(&"flash_strong", is_ap or damage >= 30)
	_jerk(target)
	var mark := &"hit"
	if after <= 0:
		mark = &"kill"
	elif is_ap:
		mark = &"ap"
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null and hud.has_method(&"mark_hit"):
		hud.call(&"mark_hit", mark)
	if blocked:
		_surface_kind(&"block", global_position)
		return
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound == null:
		return
	var place := global_position
	if head and sound.has_method(&"hit_head_at"):
		sound.call(&"hit_head_at", place)
		return
	var tone := body_tone
	if sound.has_method(&"material_at"):
		sound.call(&"material_at", tone, place)
	elif sound.has_method(&"material"):
		sound.call(&"material", tone)


## Тембр тела: щит, пластина или мясо.
func _body_tone(target: Node) -> StringName:
	var label := StringName(str(target.get("kind")))
	if label == &"shield":
		return &"shield"
	if "shield_raised" in target and target.get("shield_raised") == true:
		return &"shield"
	var front: Variant = target.get("plate_front")
	var side: Variant = target.get("plate_side")
	# Живые пластины спереди или сбоку считаются бронёй для звука попадания.
	if (front is int and int(front) > 0) or (side is int and int(side) > 0):
		return &"armor"
	if target.has_meta(&"affix_plate"):
		return &"armor"
	return &"flesh"


## Короткий толчок тела цели по направлению пули. Тяжёлые тела получают меньший сдвиг.
func _jerk(target: Node) -> void:
	if not ("_knock" in target):
		return
	var label := str(target.get("kind"))
	var heavy := (
		label == "shield" or label == "heavy" or label == "elite"
		or label.begins_with("boss") or label.begins_with("mini")
	)
	var scale := Config.JERK_HEAVY if heavy else Config.JERK_LIGHT
	scale *= clampf(float(damage) / 12.0, 0.45, 2.0)
	var knock: Vector3 = target.get("_knock")
	if heavy and knock.length() > Config.JERK_HEAVY * 2.0:
		knock = knock.normalized() * Config.JERK_HEAVY
		if "_stagger" in target and float(target.get("_stagger")) > 0.12:
			target.set("_stagger", 0.08)
	target.set("_knock", knock + direction * scale)
	if "_stagger" in target:
		var bump := 0.03 if heavy else 0.05
		if float(target.get("_stagger")) < bump:
			target.set("_stagger", bump)


## Звук и искра по материалу укрытия, если прочность уже снял _chip_cover (крошение укрытия).
func _surface(cover: Node, bounced: bool) -> void:
	if cover.is_in_group(&"hazards"):
		return
	var kind: StringName = &"concrete"
	if cover.get("explosive") == true:
		kind = &"barrel"
	else:
		var mat: Variant = cover.get("material_id")
		if mat is StringName:
			kind = mat
	var place := global_position
	if cover is Node3D:
		place = (cover as Node3D).global_position
	_surface_kind(kind, place, not bounced)


## Искра и звук материала в точке попадания. voiced выключает звук при рикошете.
func _surface_kind(kind: StringName, place: Vector3, voiced: bool = true) -> void:
	var effects := get_tree().get_first_node_in_group(&"effects")
	if effects != null and effects.has_method(&"impact"):
		effects.call(&"impact", place, kind)
	if not voiced:
		return
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null and sound.has_method(&"material_at"):
		sound.call(&"material_at", kind, place)
	elif sound != null and sound.has_method(&"material"):
		sound.call(&"material", kind)


## Чужая пуля рядом с героем трясёт прицел и мигает панель урона.
func _suppress_near_player() -> void:
	_suppress_left -= get_physics_process_delta_time()
	if _suppress_left > 0.0:
		return
	if _player_node == null or not is_instance_valid(_player_node):
		_player_node = get_tree().get_first_node_in_group(&"player") as Node3D
	if _player_node == null:
		return
	var reach := Config.SUPPRESS_RADIUS * Config.SUPPRESS_RADIUS
	if global_position.distance_squared_to(_player_node.global_position) > reach:
		return
	_suppress_left = 0.25
	_player_node.call("add_aim_shake", Config.SUPPRESS_SHAKE)
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		hud.call("pulse_damage")
