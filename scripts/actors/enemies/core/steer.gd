## Шаг противника по полу: обход укрытия, расталкивание, высота и удержание внутри арены.
## Тела зовут move_target, finish_move и keep_height. Стенд fsm_trace задаёт часы и метку trace_id. Без метки путь игры тот же. extends RefCounted.
## Док: docs/DESIGN_BIBLE.md

extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает spawn_entry.gd (вход тела через дверь).
const SpawnEntry := preload("res://scripts/world/spawn_entry.gd")
## Подключает squad.gd (слоты окружения).
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")


## Часы стенда. −1 — Time.get_ticks_msec.
static var _now_msec: int = -1
## Для модулей и проверок: линтер считает `_now_msec` приватным.
static var now_msec: int:
	get:
		return _now_msec
	set(value):
		_now_msec = value


## Задаёт часы стенда. Отрицательное значение возвращает часы движка.
static func set_now(msec: int) -> void:
	_now_msec = msec


## Сбрасывает часы, кэш взгляда, сетку расталкивания и кэш тактики. Стенд зовёт между прогонами.
static func reset_stand() -> void:
	_now_msec = 0
	_see_until.clear()
	_apart_frame = -1
	_apart_grid.clear()
	Squad.reset_cache()


## Текущие миллисекунды: часы стенда или Time.get_ticks_msec.
static func _now() -> int:
	return _now_msec if _now_msec >= 0 else Time.get_ticks_msec()


## Идентификатор для шага ИИ и фланга. Стенд может задать trace_id.
static func nid(body: Variant) -> int:
	if typeof(body) != TYPE_OBJECT or not is_instance_valid(body):
		return 0
	var obj := body as Object
	if obj.has_meta(&"trace_id"):
		return int(obj.get_meta(&"trace_id"))
	return obj.get_instance_id()


## Кадр физики. Стенд задаёт trace_frame, иначе Engine.
static func phys_frame(body: Object) -> int:
	if body != null and body.has_meta(&"trace_frame"):
		return int(body.get_meta(&"trace_frame"))
	return Engine.get_physics_frames()


## Скорость шага. Аура офицера ускоряет рядовых в радиусе с прямой видимостью. Числа — config.gd.
static func pace(_tree: SceneTree, base: float, body: Node = null) -> float:
	if body != null and _officer_aura(body):
		return base * (1.0 + Config.OFFICER_SPEED_BONUS)
	return base


## Шаг паузы атаки. Аура офицера сокращает паузу. Замах не сжимается. Числа — config.gd.
static func cool_delta(body: Node, delta: float) -> float:
	if _officer_aura(body):
		return delta / (1.0 - Config.OFFICER_WAIT_CUT)
	return delta


## Рядом живой офицер и взгляд до него доходит.
static func _officer_aura(body: Node) -> bool:
	var off := Squad.nearest_officer(body)
	if off == null:
		return false
	var spatial := body as Node3D
	if spatial == null:
		return false
	return sees(spatial, off.global_position)


static var _apart_frame: int = -1
static var _apart_grid: Dictionary = { }


## Снимает покой поста: смена точки, замах или удар.
static func wake(body: CharacterBody3D) -> void:
	if body.has_meta(&"post_rest"):
		body.remove_meta(&"post_rest")


## Тело стоит в коридоре по данным тактики.
static func in_corridor(body: Variant) -> bool:
	if typeof(body) != TYPE_OBJECT or not is_instance_valid(body) or not (body is Node3D):
		return false
	var spatial := body as Node3D
	var tactics := _tactics_of(spatial)
	if tactics == null or not tactics.has_method(&"in_corridor"):
		return false
	return bool(tactics.call(&"in_corridor", spatial.global_position))


## Стенд без физического движка Jolt: сдвиг по скорости. Игра — move_and_slide. В стену скорость не гасится, скользит вдоль.
static func _slide(body: CharacterBody3D) -> void:
	if not in_corridor(body):
		_nav_rules(body)
		_slide_along_wall(body)
	if body.has_meta(&"trace_id"):
		var v: Vector3 = body.velocity
		v.y = 0.0
		body.global_position += v * (1.0 / 60.0)
		return
	var before := Vector3(body.velocity.x, 0.0, body.velocity.z)
	body.move_and_slide()
	if before.length_squared() < 0.04:
		return
	if body.get_slide_collision_count() <= 0:
		return
	var keep := before
	var first_n := Vector3.ZERO
	for i: int in body.get_slide_collision_count():
		var hit := body.get_slide_collision(i)
		var n: Vector3 = hit.get_normal()
		n.y = 0.0
		if n.length_squared() < 0.01:
			continue
		n = n.normalized()
		if first_n.length_squared() < 0.01:
			first_n = n
		if keep.dot(n) < 0.0:
			keep -= n * keep.dot(n)
	keep.y = 0.0
	if keep.length_squared() < 0.01 and first_n.length_squared() > 0.01:
		var tang := Vector3(-first_n.z, 0.0, first_n.x)
		if before.dot(tang) < 0.0:
			tang = -tang
		keep = tang * before.length()
	if keep.length_squared() < 0.01:
		return
	body.velocity.x = keep.x
	body.velocity.z = keep.z


## Если слева или справа стена близко, убирает шаг в неё.
static func _slide_along_wall(body: CharacterBody3D) -> void:
	var v := Vector3(body.velocity.x, 0.0, body.velocity.z)
	if v.length_squared() < 0.04:
		return
	var fwd := v.normalized()
	var side := Vector3(-fwd.z, 0.0, fwd.x)
	var left := _cast(body, body.global_position, body.global_position + side * 0.55)
	var right := _cast(body, body.global_position, body.global_position - side * 0.55)
	if left >= 0.0 and left < 0.45 and v.dot(side) > 0.0:
		v -= side * v.dot(side)
	if right >= 0.0 and right < 0.45 and v.dot(-side) > 0.0:
		v -= (-side) * v.dot(-side)
	body.velocity.x = v.x
	body.velocity.z = v.z


## move_and_slide, либо покой если тело стоит на посту и не сдвигается.
static func slide(body: Variant, moving: bool) -> void:
	if typeof(body) != TYPE_OBJECT or not is_instance_valid(body) or not (body is CharacterBody3D):
		return
	var spatial := body as CharacterBody3D
	var stagger := 0.0
	if "_stagger" in spatial:
		stagger = float(spatial.get(&"_stagger"))
	if moving or stagger > 0.0:
		wake(spatial)
		_slide(spatial)
		return
	if bool(spatial.get_meta(&"post_rest", false)):
		spatial.velocity = Vector3.ZERO
		return
	_slide(spatial)
	var real: Vector3
	if spatial.has_meta(&"trace_id"):
		real = spatial.velocity
	else:
		real = spatial.get_real_velocity()
	real.y = 0.0
	if real.length() < 0.12:
		spatial.set_meta(&"post_rest", true)


## Слабое расталкивание по соседям в ячейке, не по всей комнате.
static func apart(body: Variant) -> void:
	if typeof(body) != TYPE_OBJECT or not is_instance_valid(body) or not (body is CharacterBody3D):
		return
	var spatial: CharacterBody3D = body as CharacterBody3D
	var weight := Config.SEPARATION_WEIGHT
	if weight <= 0.0:
		return
	var stride := maxi(1, Config.APART_STRIDE)
	if (phys_frame(spatial) + nid(spatial)) % stride != 0:
		return
	var kind := StringName(str(spatial.get(&"kind")))
	if kind == &"medic" or kind == &"summoner":
		return
	_fill_apart(spatial)
	var self_r := Config.body_radius(kind)
	var cell := _apart_cell(spatial.global_position)
	var push := Vector3.ZERO
	var hall := in_corridor(spatial)
	var axis := _hall_axis(spatial) if hall else Vector3.ZERO
	var ahead := false
	for dx: int in [-1, 0, 1]:
		for dz: int in [-1, 0, 1]:
			var bucket: Variant = _apart_grid.get(Vector2i(cell.x + dx, cell.y + dz), [])
			for other: Variant in bucket:
				if other == spatial or other == null or not is_instance_valid(other):
					continue
				if not (other is Node3D):
					continue
				var mate := other as Node3D
				var gap: Vector3 = spatial.global_position - mate.global_position
				gap.y = 0.0
				var his := Config.body_radius(StringName(str(mate.get(&"kind"))))
				var need := self_r + his + 0.08
				if hall and axis.length_squared() > 0.01:
					var along_m: float = (mate.global_position - spatial.global_position).dot(axis)
					if along_m > 0.05 and along_m < Config.CORRIDOR_AHEAD_M:
						ahead = true
				var dist := gap.length()
				if dist >= need or dist < 0.0001:
					continue
				if not hall and _yield_narrow(spatial, mate):
					return
				push += gap.normalized() * (need - dist) / need
	if hall:
		if axis.length_squared() < 0.01:
			return
		if ahead:
			var fwd := Vector3(spatial.velocity.x, 0.0, spatial.velocity.z).dot(axis)
			if fwd > 0.0:
				spatial.velocity -= axis * fwd
		if push.length_squared() < 0.0001:
			return
		var along := Vector3(spatial.velocity.x, 0.0, spatial.velocity.z).dot(axis)
		push = axis * push.dot(axis)
		spatial.velocity += push * weight
		var now := Vector3(spatial.velocity.x, 0.0, spatial.velocity.z).dot(axis)
		if absf(now) < absf(along):
			spatial.velocity += axis * (along - now)
		return
	if push.length_squared() < 0.0001:
		return
	if not is_instance_valid(spatial):
		return
	push = _apart_along(spatial, push)
	push = _apart_from_wall(spatial, push)
	if push.length_squared() < 0.0001:
		return
	spatial.velocity += push * weight


## Поперечную составляющую в стену обнуляет, вдоль стены оставляет.
static func _apart_from_wall(body: CharacterBody3D, push: Vector3) -> Vector3:
	if in_corridor(body):
		return push
	var pos := body.global_position
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var hit := _cast(body, pos, pos + d * 0.55)
		if hit >= 0.0 and hit < 0.45:
			var into := push.dot(d)
			if into > 0.0:
				push -= d * into
	return push


## В узком проходе толкает только вдоль хода, не в стену слева/справа.
static func _apart_along(body: CharacterBody3D, push: Vector3) -> Vector3:
	var tactics := _tactics_of(body)
	var passage := 8.0
	if tactics != null and tactics.has_method(&"passage_at"):
		passage = float(tactics.call(&"passage_at", body.global_position))
	if passage >= Config.HALL_SIDE_M:
		return push
	var along := Vector3(body.velocity.x, 0.0, body.velocity.z)
	if along.length_squared() < 0.04:
		var player := _player_of()
		if tactics != null and player != null and tactics.has_method(&"nav_field"):
			var nav: Variant = tactics.call(&"nav_field")
			if nav != null:
				var nxt: Vector3 = nav.step_toward(body.global_position, false, false)
				along = Vector3(nxt.x - body.global_position.x, 0.0, nxt.z - body.global_position.z)
	along.y = 0.0
	if along.length_squared() < 0.0001:
		return Vector3.ZERO
	along = along.normalized()
	var side := Vector3(-along.z, 0.0, along.x)
	if _cast(body, body.global_position, body.global_position + side * 1.2) >= 0.0:
		if _cast(body, body.global_position, body.global_position - side * 1.2) >= 0.0:
			return along * push.dot(along)
	return along * push.dot(along)


## Собирает живые тела кадра в ячейки сетки расталкивания.
static func _fill_apart(body: CharacterBody3D) -> void:
	var frame := phys_frame(body)
	if frame == _apart_frame:
		return
	_apart_frame = frame
	_apart_grid.clear()
	for other: Variant in Squad.living(body):
		if other == null or not is_instance_valid(other) or not (other is Node3D):
			continue
		var mate := other as Node3D
		var key := _apart_cell(mate.global_position)
		if not _apart_grid.has(key):
			_apart_grid[key] = []
		(_apart_grid[key] as Array).append(mate)


## Ячейка сетки расталкивания по точке на полу.
static func _apart_cell(at: Vector3) -> Vector2i:
	var size := Config.APART_CELL
	return Vector2i(int(floor(at.x / size)), int(floor(at.z / size)))


## Взгляд доходит до цели. Один ящик пропускает, второй и стена закрывают.
static func sees(body: Node3D, target: Vector3) -> bool:
	return sees_from(body, body.global_position, target)


## Кэш закрытого взгляда: ключ тела и квантованные точки.
static var _see_until: Dictionary = { }


## Тот же взгляд, но из заданной точки, не из глаз тела.


## Взгляд из точки from (откуда смотрим) до цели. Один ящик пропускает, второй и стена закрывают.
static func sees_from(body: Node3D, from: Vector3, target: Vector3) -> bool:
	var id := nid(body)
	# Квант 0,5 м и упаковка четырёх байт в один ключ кэша взгляда.
	var qx := int(floor(target.x * 2.0)) + 128
	var qz := int(floor(target.z * 2.0)) + 128
	var fx := int(floor(from.x * 2.0)) + 128
	var fz := int(floor(from.z * 2.0)) + 128
	var pack := (qx & 255) | ((qz & 255) << 8) | ((fx & 255) << 16) | ((fz & 255) << 24)
	var now := _now()
	if not body.has_meta(&"trace_id"):
		var bucket: Variant = _see_until.get(id, null)
		if bucket is Dictionary:
			var until := int((bucket as Dictionary).get(pack, 0))
			if until > now:
				return false
	var eye := from
	eye.y = Config.ENEMY_EYE_HEIGHT
	var to := target
	to.y = Config.ENEMY_EYE_HEIGHT
	var first := _ray(body, eye, to, [])
	var ok := first.is_empty()
	if not ok:
		var blocker := first.get("collider") as CollisionObject3D
		if blocker != null and (blocker.collision_layer & Config.LAYER_COVER) != 0:
			ok = _ray(body, eye, to, [blocker]).is_empty()
	# Кэш только «закрыто»: открытый створ не держим, иначе новая стена остаётся прозрачной.
	if not ok:
		if _see_until.size() > 96:
			_see_until.clear()
		var row: Dictionary = _see_until.get(id, { })
		if row.size() > 24:
			row.clear()
		row[pack] = now + int(Config.SEE_CACHE * 1000.0)
		_see_until[id] = row
	return ok


## Этот кадр — тик навигации. urgent (замах, очередь, стан) всегда да.
## Счётчик на теле: ручные _physics_process в проверках тоже шагают, не physics_frames.
static func think_now(body: Object, urgent: bool = false) -> bool:
	if SpawnEntry.locked(body):
		return false
	if urgent:
		return true
	var stride := maxi(1, Config.AI_STRIDE)
	var n := int(body.get_meta(&"ai_clock", 0))
	body.set_meta(&"ai_clock", n + 1)
	if n == 0:
		return true
	return (n + nid(body)) % stride == 0


## Сжимает паузы атаки в кадры без навигации, чтобы AI_STRIDE не растягивал интервалы.
static func coast_combat(body: Object, delta: float) -> void:
	var step := cool_delta(body as Node, delta)
	if "_fire_wait" in body:
		body.set("_fire_wait", maxf(0.0, float(body.get("_fire_wait")) - step))
	if "_melee_wait" in body:
		body.set("_melee_wait", maxf(0.0, float(body.get("_melee_wait")) - step))
	if "_wait" in body:
		body.set("_wait", maxf(0.0, float(body.get("_wait")) - step))
	if "_grenade_wait" in body:
		body.set("_grenade_wait", maxf(0.0, float(body.get("_grenade_wait")) - step))
	if "_aim_wait" in body:
		body.set("_aim_wait", maxf(0.0, float(body.get("_aim_wait")) - step))
	if "_gun_reload" in body:
		body.set("_gun_reload", maxf(0.0, float(body.get("_gun_reload")) - step))
	if "_hang" in body:
		body.set("_hang", maxf(0.0, float(body.get("_hang")) - step))


## Дальше LOD_FAR: упрощённый ход.
static func is_far(body: Node3D, player: Node3D) -> bool:
	if player == null:
		return false
	var far_sq := Config.LOD_FAR * Config.LOD_FAR
	return body.global_position.distance_squared_to(player.global_position) > far_sq


## Вид тела: свойство kind, иначе мета.
static func kind_of(body: Object) -> StringName:
	if body == null:
		return &""
	var value: Variant = body.get(&"kind")
	if value != null:
		return StringName(value)
	if body.has_meta(&"kind"):
		return StringName(body.get_meta(&"kind"))
	return &""


## Стрелок, снайпер, гранатомётчик, ветеран, пулемёт: к посту, не к 6 м.
static func is_ranged(body: Object) -> bool:
	var kind := kind_of(body)
	return (
		kind == &"shooter"
		or kind == &"sniper"
		or kind == &"grenadier"
		or kind == &"heavy"
		or kind == &"elite"
	)


## Одна комната и прямой взгляд. Коридор и чужая комната — нет.
static func fight_space(body: Node3D, player: Node3D) -> bool:
	if body != null and body.has_meta(&"rush"):
		return not bool(body.get_meta(&"rush"))
	if body == null or player == null:
		return false
	var tactics := _tactics_of(body)
	var same := true
	if tactics != null and tactics.has_method(&"same_room"):
		same = bool(tactics.call(&"same_room", body, player))
	return same and sees(body, player.global_position)


## Слоты только у контактных в бою (та же комната, взгляд, ≤ TRANSIT). Дальние — посты, не слоты.
static func slot_ok(body: Node3D, player: Node3D) -> bool:
	if is_ranged(body):
		return false
	if not fight_space(body, player):
		return false
	return body.global_position.distance_to(player.global_position) <= Config.TRANSIT_DIST


## Контактные: транзит — чужая комната или нет взгляда. Бой — та же комната и взгляд.
## Дальние: транзит, пока нет взгляда в той же комнате.
static func rush_mode(body: Node3D, player: Node3D) -> bool:
	if body != null and body.has_meta(&"rush"):
		return bool(body.get_meta(&"rush"))
	if body == null or player == null:
		return false
	var space := fight_space(body, player)
	if is_ranged(body):
		body.set_meta(&"rush_on", not space)
		return not space
	## До TRANSIT ещё транзит: иначе в большой комнате бой включается в 13 м и transit_rush падает.
	var dist := body.global_position.distance_to(player.global_position)
	var rush := (not space) or dist > Config.TRANSIT_DIST - 0.65
	body.set_meta(&"rush_on", rush)
	return rush


## Ход транзита: только шаг поля к игроку, без слотов.
static func rush_chase(body: CharacterBody3D, player: Node3D) -> void:
	if body == null or player == null:
		return
	var dest := Squad.goal(body, player.global_position)
	var steered := move_target(body, dest)
	var pull := steered - body.global_position
	pull.y = 0.0
	if pull.length() <= Config.AIM_RAY_EPSILON:
		return
	var dir := pull / pull.length()
	body.velocity = Vector3(dir.x, 0.0, dir.z) * pace(body.get_tree(), float(body.get(&"speed")), body)
	if body.has_method(&"face"):
		body.call(&"face", dir)


## Маска и слайды: дальние без враг–враг.
static func apply_lod(body: CharacterBody3D, far: bool) -> void:
	if not body.has_meta(&"home_mask"):
		body.set_meta(&"home_mask", body.collision_mask)
	body.max_slides = 1 if far else Config.ENEMY_MAX_SLIDES
	body.collision_mask = Config.MASK_BODY if far else int(body.get_meta(&"home_mask"))


## Расталкивание и слайд. Дальние и покой без жетона вне TOKEN_REST не считают соседей.
static func finish_move(
	body: CharacterBody3D,
	moving: bool,
	far: bool,
	dist: float,
	token: bool,
) -> void:
	if body == null or not is_instance_valid(body):
		return
	apply_lod(body, far)
	if far:
		slide(body, moving)
		return
	if not token and dist > Config.TOKEN_REST and not moving:
		# Без соседей, но без post_rest: иначе тело замирает до конца боя.
		body.velocity = Vector3.ZERO
		return
	apart(body)
	slide(body, moving)


## Луч взгляда и что он встретил первым.
static func _ray(
	body: Node3D,
	from: Vector3,
	to: Vector3,
	skip: Array,
	mask: int = 0,
) -> Dictionary:
	var world := body.get_world_3d()
	if world == null:
		return { }
	var params := PhysicsRayQueryParameters3D.create(from, to)
	params.collision_mask = Config.MASK_SOLID if mask == 0 else mask
	if mask == Config.MASK_BODY:
		params.hit_from_inside = true
	var exclude: Array[RID] = []
	if body is CollisionObject3D:
		exclude.append((body as CollisionObject3D).get_rid())
	for item: Variant in skip:
		if item is CollisionObject3D:
			exclude.append((item as CollisionObject3D).get_rid())
	params.exclude = exclude
	return world.direct_space_state.intersect_ray(params)


## Ось коридора в этой точке. Нет тактики — нулевой вектор.
static func _hall_axis(body: Node3D) -> Vector3:
	var tactics := _tactics_of(body)
	if tactics == null or not tactics.has_method(&"corridor_axis"):
		return Vector3.ZERO
	var axis: Vector3 = tactics.call(&"corridor_axis", body.global_position)
	axis.y = 0.0
	if axis.length_squared() < 0.01:
		return Vector3.ZERO
	return axis.normalized()


## В коридоре или в очереди у входа: только ось, без поста и слотов.
static func hall_duty(body: Variant, player: Variant) -> bool:
	if typeof(body) != TYPE_OBJECT or not is_instance_valid(body) or not (body is Node3D):
		return false
	if typeof(player) != TYPE_OBJECT or not is_instance_valid(player) or not (player is Node3D):
		return false
	var spatial := body as Node3D
	var hunter := player as Node3D
	var tactics := _tactics_of(spatial)
	if tactics != null and tactics.has_method(&"_on_hall_duty"):
		return bool(tactics.call(&"_on_hall_duty", spatial, hunter.global_position))
	return in_corridor(spatial)


## Шаг по оси коридора. да — этот кадр уже закрыт, стрелять нельзя.
static func chase_hall(body: Variant, player: Variant) -> bool:
	if not hall_duty(body, player):
		return false
	if not (body is CharacterBody3D) or not (player is Node3D):
		return false
	var spatial: CharacterBody3D = body as CharacterBody3D
	var hunter: Node3D = player as Node3D
	wake(spatial)
	## dest уже hall_goal из tactics.goal. Второй hall_goal в move_target сажает у рта AABB.
	var dest := Squad.goal(spatial, hunter.global_position)
	var pull: Vector3 = dest - spatial.global_position
	pull.y = 0.0
	if pull.length() > Config.AIM_RAY_EPSILON:
		spatial.velocity = pull.normalized() * pace(
			spatial.get_tree(), float(spatial.get(&"speed")), spatial
		)
		if spatial.has_method(&"face"):
			spatial.call(&"face", pull.normalized())
	else:
		spatial.velocity = Vector3.ZERO
	finish_move(
		spatial,
		pull.length() > 0.05,
		false,
		spatial.global_position.distance_to(hunter.global_position),
		false,
	)
	keep_height(spatial, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
	return true


## Куда шагнуть в этот кадр: к цели или вдоль стены, не в неё.
## Ось коридора — только hall_duty (очередь / чужая комната), не голый AABB:
## AABB часто заходит в комнату игрока и тогда удар не начинается.
static func move_target(body: Node3D, goal: Vector3) -> Vector3:
	if hall_duty(body, _player_of()):
		var tactics := _tactics_of(body)
		if tactics != null and tactics.has_method(&"hall_goal"):
			return tactics.call(&"hall_goal", body, goal)
		return goal
	if body.has_meta(&"nav_detour"):
		var detour: Vector3 = body.get_meta(&"nav_detour")
		if body.global_position.distance_to(detour) < 0.55:
			body.remove_meta(&"nav_detour")
		else:
			goal = detour
	var from := body.global_position
	var tactics := _tactics_of(body)
	if tactics != null and tactics.has_method(&"nav_field"):
		var nav: Variant = tactics.call(&"nav_field")
		var far := Vector3(goal.x - from.x, 0.0, goal.z - from.z).length()
		if nav != null and far > 2.0:
			goal = nav.step_to(from, goal)
	var flat_goal := goal
	flat_goal.y = from.y
	var wish := flat_goal - from
	wish.y = 0.0
	if wish.length() < 0.35:
		return flat_goal
	var dir := wish.normalized()
	var origin := _eye(body)
	var kind := StringName(str(body.get(&"kind")))
	var rad := Config.body_radius(kind)
	var probe := Config.ENEMY_PROBE_DISTANCE + rad
	var ahead := _cast(body, origin, origin + dir * probe)
	if ahead < 0.0:
		var block := _ray(
			body,
			origin,
			origin + dir * (probe + 1.2),
			[],
			Config.MASK_BODY,
		)
		if not block.is_empty():
			ahead = origin.distance_to(block.get("position", origin + dir))
	if ahead < 0.0 and _walk_clear(body, from, flat_goal):
		return flat_goal
	var left := Vector3(-dir.z, 0.0, dir.x)
	var left_open := _cast(body, origin, origin + left * probe)
	var right_open := _cast(body, origin, origin - left * probe)
	if left_open < 0.0:
		left_open = probe
	if right_open < 0.0:
		right_open = probe
	var left_point := from + left * Config.ENEMY_FLANK_STEP
	var right_point := from - left * Config.ENEMY_FLANK_STEP
	var pick_left := left_open > right_open + 0.25
	if absf(left_open - right_open) <= 0.25:
		pick_left = left_point.distance_squared_to(flat_goal) <= right_point.distance_squared_to(
			flat_goal
		)
	var last_side := int(body.get_meta(&"nav_side", 0))
	if absf(left_open - right_open) < 0.8 and last_side != 0:
		pick_left = last_side > 0
	body.set_meta(&"nav_side", 1 if pick_left else -1)
	var side := left if pick_left else -left
	if ahead >= 0.0 and ahead < probe + 0.4:
		return from + side * Config.ENEMY_FLANK_STEP
	var step := minf(wish.length(), 1.6)
	return from + dir * step + side * 0.9


## Прямой ход по полу: стена, окно и ящик закрывают. Взгляд сквозь окно сюда не входит.
static func _walk_clear(body: Node3D, from: Vector3, to: Vector3) -> bool:
	var eye := from
	eye.y = Config.ENEMY_EYE_HEIGHT
	var aim := to
	aim.y = Config.ENEMY_EYE_HEIGHT
	return _ray(body, eye, aim, [], Config.MASK_BODY).is_empty()


## Точка глаз над полом.
static func _eye(body: Node3D) -> Vector3:
	var from := body.global_position
	from.y = Config.ENEMY_EYE_HEIGHT
	return from


static var _probe: SphereShape3D
static var _core: SphereShape3D


## Держит тело на полу и защёлкивает его внутрь, если оно уже за стеной.
static func keep_height(body: CharacterBody3D, height: float) -> void:
	body.velocity.y = 0.0
	_stay_inside(body)
	if absf(body.global_position.y - height) <= 0.04:
		return
	body.global_position.y = height


## Точка внутри арены с отступом от стены. В осаде — весь комплекс из трёх помещений.
static func inside(at: Vector3, pad: float) -> Vector3:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		var siege := tree.get_first_node_in_group(&"siege")
		if siege != null and bool(siege.call(&"active")):
			var hx := Config.SIEGE_HALF_X - pad
			var hz := Config.SIEGE_HALF_Z - pad
			return Vector3(clampf(at.x, -hx, hx), at.y, clampf(at.z, -hz, hz))
		var walls = null if SceneContext.current == null else SceneContext.current.walls
		if walls != null:
			return walls.clamp_inside(at, pad) as Vector3
		var tactics := tree.get_first_node_in_group(&"tactics")
		if tactics != null and tactics.has_method(&"clamp_world"):
			return tactics.call(&"clamp_world", at, pad) as Vector3
	## Нет маски и тактики: осада, меню или стенд без layout — квадрат арены из config.gd.
	var h := Config.ARENA_HALF_EXTENT - pad
	return Vector3(clampf(at.x, -h, h), at.y, clampf(at.z, -h, h))


## Точка свиты. Если кольцо вылезает за стену, шаг сдвигается к центру.
static func muster(origin: Vector3, offset: Vector3, pad: float) -> Vector3:
	var wanted := origin + offset
	var spot := inside(wanted, pad)
	if spot.distance_squared_to(wanted) <= 0.04:
		return spot
	var inward := Vector3(-origin.x, 0.0, -origin.z)
	if inward.length_squared() < 0.25:
		inward = -offset
	if inward.length_squared() < 0.01:
		inward = Vector3.FORWARD
	return inside(origin + inward.normalized() * maxf(offset.length(), 1.2), pad)


## Обнуляет скорость наружу, если корпус уже у стены.
static func _stay_inside(body: CharacterBody3D) -> void:
	var pad := Config.ENEMY_RADIUS
	var shape_node := body.get_child(0) as CollisionShape3D
	if shape_node != null and shape_node.shape is CapsuleShape3D:
		pad = (shape_node.shape as CapsuleShape3D).radius
	elif shape_node != null and shape_node.shape is SphereShape3D:
		pad = (shape_node.shape as SphereShape3D).radius
	var pos := body.global_position
	var held := inside(pos, pad + 0.08)
	if is_equal_approx(held.x, pos.x) and is_equal_approx(held.z, pos.z):
		return
	if not is_equal_approx(held.x, pos.x):
		body.velocity.x = 0.0
	if not is_equal_approx(held.z, pos.z):
		body.velocity.z = 0.0
	if "_knock" in body:
		var knock: Vector3 = body.get(&"_knock")
		if not is_equal_approx(held.x, pos.x):
			knock.x = 0.0
		if not is_equal_approx(held.z, pos.z):
			knock.z = 0.0
		body.set(&"_knock", knock)
	body.global_position = Vector3(held.x, pos.y, held.z)


## Выталкивает тело, которое застряло в ящике.
static func unstick(body: CharacterBody3D) -> void:
	if in_corridor(body):
		return
	if body != null and body.has_meta(&"trace_id"):
		return
	var stride := maxi(1, Config.APART_STRIDE)
	if (phys_frame(body) + nid(body)) % stride != 0:
		return
	_release(body)
	_leave_corner(body)
	if float(body.get_meta(&"buried", 0.0)) > 0.0:
		return
	var wanted := body.velocity
	wanted.y = 0.0
	var moved := body.get_real_velocity()
	moved.y = 0.0
	if wanted.length() < 0.6 or moved.length() > wanted.length() * 0.45:
		return
	var origin := body.global_position
	var best := Vector3.ZERO
	var best_clear := 0.0
	for step: int in 8:
		var angle := TAU * float(step) / 8.0
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		if dir.dot(wanted) > 0.2:
			continue
		var clear := _cast(body, origin, origin + dir * 1.4)
		if clear < 0.0:
			clear = 1.4
		if clear > best_clear:
			best_clear = clear
			best = dir
	if best_clear < 0.45:
		return
	body.velocity = best * wanted.length()


## Угол двух стен: скорость к свободной клетке, координату не пишем.
static func _leave_corner(body: CharacterBody3D) -> void:
	if in_corridor(body):
		return
	var tactics := _tactics_of(body)
	if tactics == null or not tactics.has_method(&"nav_field"):
		return
	var nav: Variant = tactics.call(&"nav_field")
	if nav == null or not nav.has_method(&"is_corner"):
		return
	if not bool(nav.is_corner(body.global_position)):
		return
	var pad := Config.ENEMY_RADIUS + Config.POST_WALL_PAD
	var nxt: Vector3 = nav.uncorner(body.global_position, pad)
	var pull := Vector3(nxt.x - body.global_position.x, 0.0, nxt.z - body.global_position.z)
	if pull.length_squared() < 0.04:
		return
	var cap := maxf(_pace_cap(body), 1.2)
	body.velocity = pull.normalized() * cap


## Отпускает тело после выталкивания.
static func _release(body: CharacterBody3D) -> void:
	if body.get_world_3d() == null:
		return
	if not _buried(body):
		body.set_meta(&"buried", 0.0)
		return
	body.velocity = _push_out(body) * maxf(body.velocity.length(), 1.2)
	var buried := float(body.get_meta(&"buried", 0.0)) + body.get_physics_process_delta_time()
	body.set_meta(&"buried", buried)
	if buried < 2.4:
		return
	body.set_meta(&"buried", 0.0)
	if body.has_method(&"take_damage") and int(body.get("hp")) > 0:
		body.remove_meta(&"affix")
		body.set(&"hp", 1)
		body.call(&"take_damage", 1)


## Форма капсулы, которой тело упирается в мир.
static func _core_shape() -> SphereShape3D:
	if _core == null:
		_core = SphereShape3D.new()
		_core.radius = 0.06
	return _core


## Корпус оказался внутри твёрдого.
static func _buried(body: CharacterBody3D) -> bool:
	var world := body.get_world_3d()
	if world == null:
		return false
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _core_shape()
	params.transform = Transform3D(Basis.IDENTITY, body.global_position)
	params.collision_mask = Config.MASK_BODY
	params.exclude = [body.get_rid()]
	return not world.direct_space_state.intersect_shape(params, 1).is_empty()


## Сдвигает корпус из твёрдого по нормали.
static func _push_out(body: CharacterBody3D) -> Vector3:
	var world := body.get_world_3d()
	if world == null:
		return Vector3.RIGHT
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _core_shape()
	params.transform = Transform3D(Basis.IDENTITY, body.global_position)
	params.collision_mask = Config.MASK_BODY
	params.exclude = [body.get_rid()]
	var push := Vector3.ZERO
	for hit: Dictionary in world.direct_space_state.intersect_shape(params, 4):
		var other := hit.get("collider") as Node3D
		if other == null:
			continue
		var away := body.global_position - other.global_position
		away.y = 0.0
		if away.length_squared() < 0.01:
			away = Vector3.RIGHT
		push += away.normalized()
	if push.length_squared() < 0.01:
		return Vector3.RIGHT
	return push.normalized()


## Форма пробы для выталкивания.
static func _probe_shape() -> SphereShape3D:
	if _probe == null:
		_probe = SphereShape3D.new()
		_probe.radius = Config.ENEMY_RADIUS * 0.9
	return _probe


## Проба формы по направлению шага.
static func _cast(body: Node3D, from: Vector3, to: Vector3) -> float:
	var world := body.get_world_3d()
	if world == null:
		return -1.0
	var motion := to - from
	if motion.length_squared() < 0.0001:
		return -1.0
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _probe_shape()
	params.transform = Transform3D(Basis.IDENTITY, from)
	params.motion = motion
	params.collision_mask = Config.MASK_BODY
	if body.has_meta(&"trace_id") and body is CollisionObject3D:
		params.exclude = [(body as CollisionObject3D).get_rid()]
	var hit := world.direct_space_state.cast_motion(params)
	if hit.size() < 2 or hit[0] >= 0.98:
		return -1.0
	return motion.length() * hit[0]


## Узкий проход: скорость режется. Нет продвижения дольше порога — соседняя клетка карты. Числа — config.gd.
static func _nav_rules(body: CharacterBody3D) -> void:
	if body.has_meta(&"trace_id"):
		return
	if in_corridor(body):
		return
	var tactics := _tactics_of(body)
	var kind := StringName(str(body.get(&"kind")))
	var passage := 8.0
	if tactics != null and tactics.has_method(&"passage_at"):
		passage = float(tactics.call(&"passage_at", body.global_position))
	# Не каждый кадр: таран и командир в узком проходе всё равно режут скорость.
	if (phys_frame(body) + nid(body)) % Config.AI_STRIDE != 0:
		if not (Config.nav_squeeze(kind) and passage + 0.001 < Config.NAV_NARROW_M):
			return
	if Config.nav_squeeze(kind) and passage + 0.001 < Config.NAV_NARROW_M:
		var cap := _pace_cap(body) * Config.NAV_WIDE_SQUEEZE
		if cap < 0.05:
			cap = 1.2 * Config.NAV_WIDE_SQUEEZE
		var xz := Vector3(body.velocity.x, 0.0, body.velocity.z)
		if xz.length() > cap:
			xz = xz.normalized() * cap
			body.velocity.x = xz.x
			body.velocity.z = xz.z
	_note_progress(body, tactics)


## Если тело долго не сдвигается, ставит скорость к соседней клетке с большим просветом.
static func _note_progress(body: CharacterBody3D, tactics: Node) -> void:
	var last: Vector3 = body.get_meta(&"nav_at", body.global_position)
	var moved := body.global_position.distance_to(last)
	var still := float(body.get_meta(&"nav_still", 0.0))
	if moved < 0.12:
		still += 1.0 / 60.0
	else:
		still = 0.0
		body.set_meta(&"nav_at", body.global_position)
	body.set_meta(&"nav_still", still)
	if still < Config.NAV_NO_PROGRESS or tactics == null:
		return
	if bool(body.get_meta(&"post_rest", false)):
		return
	body.set_meta(&"nav_still", 0.0)
	if body.has_meta(&"nav_detour"):
		body.remove_meta(&"nav_detour")
	var nav: Variant = tactics.call(&"nav_field") if tactics.has_method(&"nav_field") else null
	if nav == null or not nav.has_method(&"wider_step"):
		return
	var nxt: Vector3 = nav.wider_step(body.global_position)
	var pull := Vector3(nxt.x - body.global_position.x, 0.0, nxt.z - body.global_position.z)
	if pull.length_squared() < 0.04:
		return
	var cap := _pace_cap(body)
	body.velocity = pull.normalized() * cap


## В узком проходе тело без жетона или дальше от игрока останавливается и уступает соседу.
static func _yield_narrow(body: CharacterBody3D, mate: Node3D) -> bool:
	if in_corridor(body):
		return false
	if not Config.NAV_YIELD_ENABLE:
		return false
	var tactics := _tactics_of(body)
	if tactics == null or not tactics.has_method(&"passage_at"):
		return false
	var passage := float(tactics.call(&"passage_at", body.global_position))
	if passage + 0.001 >= Config.NAV_NARROW_M:
		return false
	var waited := float(body.get_meta(&"nav_yield", 0.0))
	if waited >= Config.NAV_YIELD:
		body.set_meta(&"nav_yield", 0.0)
		return false
	var player := _player_of()
	var my_d := 0.0
	var his_d := 0.0
	if player != null:
		my_d = body.global_position.distance_to(player.global_position)
		his_d = mate.global_position.distance_to(player.global_position)
	var my_token := Squad.may_melee(body) or Squad.may_shoot(body)
	var his_token := Squad.may_melee(mate) or Squad.may_shoot(mate)
	var yield_me := false
	if my_token != his_token:
		yield_me = not my_token
	else:
		yield_me = my_d > his_d
	if not yield_me:
		return false
	body.velocity = Vector3.ZERO
	body.set_meta(&"nav_yield", waited + 1.0 / 60.0)
	return true


## Скорость с тела. Нет поля или слишком мало — запасное значение в коде.
static func _pace_cap(body: Object) -> float:
	var raw: Variant = body.get(&"speed")
	if raw is float or raw is int:
		var cap := float(raw)
		if cap >= 0.05:
			return cap
	return 2.4


## Узел тактики из SceneContext или группы tactics.
static func _tactics_of(_body: Variant) -> Node:
	if SceneContext.current != null and SceneContext.current.tactics != null:
		return SceneContext.current.tactics
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.get_first_node_in_group(&"tactics")


## Игрок из сцены или группы. Стенды без SceneContext тоже видят тело.
static func _player_of() -> Node3D:
	if SceneContext.current != null and SceneContext.current.player != null:
		return SceneContext.current.player as Node3D
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.get_first_node_in_group(&"player") as Node3D
