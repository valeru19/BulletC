## Эффекты удара: вспышка дула, гильза, искры, кровь, обломки. Урон считает сам при взрыве, на ИИ не влияет.
## Узел создаёт main.gd. Короткие картинки — fx.gd. Кровь и куски живут в пуле до вытеснения новым следом.
## Док: docs/DESIGN_BIBLE.md › 9. Кровь; docs/IMPLEMENTED.md › Эффекты
extends Node

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает fx.gd.
const FxScript := preload("res://scripts/fx/fx.gd")
## Подключает pool.gd.
const PoolScript := preload("res://scripts/combat/pool.gd")
## Подключает harm.gd (расчёт урона).
const Harm := preload("res://scripts/combat/harm.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Качество эффектов: сколько искр держать.
var _quality: int = 1
## Сколько искр создали с запуска.
var _spark_spawns: int = 0
## Пул искр и коротких вспышек.
var _fx_pool: Node
## Пул гильз.
var _casing_pool: Node
## Пул обломков.
var _debris_pool: Node
## Пул следов на полу и стене.
var _decal_pool: Node
## Пул луж крови.
var _blood_pool: Node
## Пул кусков расчленения.
var _gore_pool: Node
## Общий свет вспышки дула.
var _muzzle: OmniLight3D
## Сколько ещё гореть вспышке дула.
var _muzzle_time: float = 0.0
## Глубина вложенного взрыва: цепь бочек зовёт explode изнутри explode через cover.gd.
var _blast_depth: int = 0
## Последний взрыв отбросил цели сверх BLAST_RAY_CAP.
var blast_ray_capped: bool = false
## Сфера запроса тел во взрыве.
var _blast_sphere: SphereShape3D


## Готовит пулы вспышек, искр и крови и слушает шину.
func _ready() -> void:
	add_to_group(&"effects")
	_fx_pool = _make_pool(&"FxPool", Config.FX_POOL_LIMIT)
	_casing_pool = _make_pool(&"CasingPool", Config.CASING_POOL_LIMIT)
	_debris_pool = _make_pool(&"DebrisPool", Config.DEBRIS_POOL_LIMIT)
	_decal_pool = _make_pool(&"DecalPool", Config.DECAL_POOL_LIMIT)
	_blood_pool = _make_pool(&"BloodPool", Config.BLOOD_POOL_LIMIT)
	_gore_pool = _make_pool(&"GorePool", Config.GORE_POOL_LIMIT)
	_fx_pool.call("prewarm", 8)
	_casing_pool.call("prewarm", 4)
	_debris_pool.call("prewarm", 4)
	_decal_pool.call("prewarm", 4)
	_blood_pool.call("prewarm", 6)
	_gore_pool.call("prewarm", 4)
	set_quality(Config.FX_QUALITY_DEFAULT)
	_blast_sphere = SphereShape3D.new()
	_muzzle = OmniLight3D.new()
	_muzzle.light_energy = 0.0
	_muzzle.omni_range = 2.4
	_muzzle.shadow_enabled = false
	add_child(_muzzle)
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus == null:
		return
	bus.connect(&"shot_fired", _on_shot)
	bus.connect(&"entity_hit", _on_hit)
	bus.connect(&"enemy_killed", _on_kill)
	bus.connect(&"cover_destroyed", _on_cover)


## Доигрывает вспышки и гасит те, чей срок кончился.
func _process(delta: float) -> void:
	if _muzzle_time <= 0.0:
		return
	_muzzle_time -= delta
	_muzzle.light_energy = Config.MUZZLE_LIGHT_ENERGY * clampf(
		_muzzle_time / Config.MUZZLE_LIGHT_TIME,
		0.0,
		1.0,
	)


## Взрыв с заданным радиусом и уроном. Самоурон героя берёт self_damage гранатомёта.
func explode_tuned(
	place: Vector3,
	source: Node,
	radius: float,
	damage: int,
	cover_damage: int,
) -> void:
	var self_hit := int(Relics.gun(&"launcher").get("self_damage", Config.BARREL_PLAYER_DAMAGE))
	_detonate(place, source, damage, radius, self_hit, cover_damage, radius, false, true)


## Обычный взрыв: вражеская граната, бочка. Если player_override меньше нуля — урон вражеского взрыва герою.
func explode(place: Vector3, source: Node, scale: float = 1.0, player_override: int = -1) -> void:
	var radius := Config.BLAST_RADIUS * scale
	var player_hit := player_override if player_override >= 0 else Config.BLAST_PLAYER_DAMAGE
	var scale_player := player_override < 0
	_detonate(
		place,
		source,
		Config.BLAST_DAMAGE,
		radius,
		player_hit,
		Config.BLAST_COVER_DAMAGE,
		Config.BARREL_CHAIN_RADIUS * scale,
		scale_player,
		false,
	)


## Шум взрыва для ночного слуха.
func _is_player_noise(source: Node) -> bool:
	if source == null or not is_instance_valid(source):
		return false
	if source.is_in_group(&"player"):
		return true
	return source.has_meta(&"from_player") and bool(source.get_meta(&"from_player"))


## Сообщает ночи о взрыве. Если взрыв героя — ещё и тактике.
func _hear_blast(place: Vector3, from_player: bool = false) -> void:
	var night := get_tree().get_first_node_in_group(&"night")
	if night != null:
		night.call(&"hear_blast", place)
	if not from_player:
		return
	var tactics := get_tree().get_first_node_in_group(&"tactics")
	if tactics != null and tactics.has_method(&"note_player_blast"):
		tactics.call(&"note_player_blast", place)


## Создаёт пул вспышек заранее.
func _make_pool(pool_name: StringName, limit: int) -> Node:
	var pool := Node.new()
	pool.name = pool_name
	pool.set_script(PoolScript)
	add_child(pool)
	pool.call("setup", limit, _make_fx.bind(pool))
	return pool


## Собирает одну вспышку для пула.
func _make_fx(pool: Node) -> Node:
	var fx := Node3D.new()
	fx.set_script(FxScript)
	fx.set("pool", pool)
	pool.add_child(fx)
	return fx


## Вспышка дула, гильза, тряска камеры и звук выстрела.
func _on_shot(is_ap: bool, place: Vector3, direction: Vector3) -> void:
	var color: Color = Config.BULLET_COLOR if is_ap else Config.RAW_BULLET_COLOR
	_muzzle.global_position = place
	_muzzle.light_color = color
	_muzzle_time = Config.MUZZLE_LIGHT_TIME
	var side := direction.cross(Vector3.UP)
	if side.length_squared() < Config.AIM_RAY_EPSILON:
		side = Vector3.RIGHT
	_play(
		_casing_pool,
		&"casing",
		place,
		Config.RAW_BULLET_COLOR,
		side.normalized() * 1.5 + Vector3.UP,
		Config.CASING_LIFETIME,
	)
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	var gun := &"rifle"
	if weapon != null:
		gun = StringName(weapon.call(&"active_gun"))
	var row := Relics.feel(gun)
	var shake := float(row.get("shake", Config.SHAKE_SHOT))
	var cam = _rig()
	if cam != null:
		cam.add_shake(shake)
		cam.add_kick(-direction, float(row.get("cam", shake)))
	_speak_shot(gun, place)


## Искра и кровь на попадании.
func _on_hit(victim: StringName, source: StringName, place: Vector3, _damage: int) -> void:
	var color := Config.BULLET_COLOR
	var kind: StringName = &"spark"
	if victim == &"cover":
		kind = &"chip"
		color = Config.COVER_COLOR
	elif source == &"enemy_bullet":
		color = Config.ENEMY_BULLET_COLOR
	if victim != &"cover":
		_burst(_fx_pool, kind, place, color, 2, Config.FX_LIFETIME)
	if source == &"player_bullet" and victim != &"cover":
		_play(
			_decal_pool,
			&"decal",
			place + Vector3(0.0, 0.04, 0.0),
			color,
			Vector3.ZERO,
			Config.DECAL_LIFETIME * 0.35,
		)
		var label := String(victim)
		if label == "elite" or label.begins_with("boss_") or label.begins_with("mini_"):
			var cam = _rig()
			if cam != null:
				cam.micro_slow()
	if victim == &"player":
		var hud := get_tree().get_first_node_in_group(&"hud")
		if hud != null:
			hud.call("pulse_damage")
		var player := get_tree().get_first_node_in_group(&"player")
		if player != null:
			player.call("add_aim_shake", Config.SUPPRESS_SHAKE)


## Кровь и куски на смерти.
func _on_kill(kind: StringName, place: Vector3, _by_ap: bool) -> void:
	var color := Config.RUNNER_COLOR
	if kind == &"shooter" or kind == &"grenadier":
		color = Config.SHOOTER_COLOR
	_burst(_debris_pool, &"chunk", place, color, 3, Config.DEBRIS_LIFETIME)
	_play(_blood_pool, &"blood", place, Config.BLOOD_COLOR, Vector3.ZERO, 0.0)
	var stop := 0.04
	var gun := &"rifle"
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null:
		gun = StringName(weapon.call(&"active_gun"))
		if weapon.has_meta(&"scoring_gun"):
			gun = StringName(weapon.get_meta(&"scoring_gun"))
		stop = float(Relics.feel(gun).get("stop", 0.04))
	# Расчленение: убийство дробовиком или смерть во время взрыва. Дистанцию дробовика отдельно не меряют.
	if gun == &"shotgun" or _blast_depth > 0:
		_burst(_gore_pool, &"gore", place, Config.BLOOD_COLOR, 3, 0.0)
	var label := String(kind)
	if label.begins_with("boss_"):
		stop += 0.02
	elif label.begins_with("mini_") or label == "elite":
		stop += 0.012
	var cam = _rig()
	if cam != null:
		cam.hit_stop(stop)
	_speak(&"kill")


## Обломки сломанного укрытия.
func _on_cover(place: Vector3) -> void:
	_burst(_debris_pool, &"chunk", place, Config.COVER_COLOR, 3, Config.DEBRIS_LIFETIME)
	_play(
		_decal_pool,
		&"decal",
		place + Vector3(0.0, 0.05, 0.0),
		Config.COVER_COLOR_BROKEN,
		Vector3.ZERO,
		Config.DECAL_LIFETIME,
	)
	var cam = _rig()
	if cam != null:
		cam.add_shake(Config.SHAKE_BREAK)


## След на стене от пули.
func mark_wall(place: Vector3, normal: Vector3) -> void:
	_play(
		_decal_pool,
		&"decal",
		place + normal * 0.05,
		Config.WALL_COLOR.lightened(0.2),
		Vector3.ZERO,
		Config.DECAL_LIFETIME,
	)


## Просит звук у узла звука.
func _speak(method: StringName, arg: Variant = null) -> void:
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound == null:
		return
	if arg == null:
		sound.call(method)
	else:
		sound.call(method, arg)


## Звук взрыва в точке детонации. Один источник — один тембр: explode и explode_tuned не делят звук.
func _speak_blast(place: Vector3, source: Node) -> void:
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound == null:
		return
	var kind := _blast_kind(source)
	if sound.has_method(&"explode_at"):
		sound.call(&"explode_at", place, kind)
		return
	sound.call(&"explode")


## Какой взрыв звучит: бочка, баллон, фугас, шрапнель или ручная граната.
func _blast_kind(source: Node) -> StringName:
	if source == null or not is_instance_valid(source):
		return &"grenade"
	if source.has_meta(&"blast_kind"):
		return StringName(str(source.get_meta(&"blast_kind")))
	if source.is_in_group(&"covers") and source.get("explosive") == true:
		return &"barrel"
	if source.is_in_group(&"hazards") and StringName(str(source.get("kind"))) == &"gas":
		return &"gas"
	if source.is_in_group(&"grenades"):
		if source.has_meta(&"lob_shrap") and bool(source.get_meta(&"lob_shrap")):
			return &"shrap"
		if source.has_meta(&"from_launcher") and bool(source.get_meta(&"from_launcher")):
			return &"he"
		return &"grenade"
	return &"grenade"


## Выстрел с точкой дула: громкость падает с дистанцией, стена глушит.
func _speak_shot(gun: StringName, place: Vector3) -> void:
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound == null:
		return
	if sound.has_method(&"shot_at"):
		var ammo := &"fmj"
		var weapon := get_tree().get_first_node_in_group(&"weapon")
		if weapon != null and weapon.has_method(&"chamber"):
			var text := String(weapon.call(&"chamber"))
			if not text.is_empty():
				var letter := text.substr(text.length() - 1, 1)
				if letter == "a":
					ammo = &"ap"
				elif letter == "f":
					ammo = &"fire"
				elif letter == "s":
					ammo = &"shrap"
				elif gun == &"launcher":
					ammo = &"he"
		sound.call(&"shot_at", gun, ammo, place, false)
		return
	sound.call(&"shot", gun)


## Короткая вспышка дула.
func flash_muzzle(place: Vector3, color: Color) -> void:
	_muzzle.global_position = place
	_muzzle.light_color = color
	_muzzle_time = Config.MUZZLE_LIGHT_TIME


## Сколько искр и крови держать, от настройки эффектов.
func set_quality(level: int) -> void:
	_quality = clampi(level, 0, 2)
	if _fx_pool == null:
		return
	var cap := 0
	if _quality == 1:
		cap = Config.SPARK_CAP_MID
	elif _quality >= 2:
		cap = Config.SPARK_CAP_HIGH
	_fx_pool.set("_limit", cap)


## Сколько искр создать на этом ударе.
func spark_spawns() -> int:
	return _spark_spawns


## Сколько искр сейчас на сцене.
func spark_live() -> int:
	if _fx_pool == null:
		return 0
	var live: Variant = _fx_pool.get("_live")
	if live is Array:
		return (live as Array).size()
	return 0


## Сколько луж крови сейчас на сцене.
func blood_live() -> int:
	return _pool_live(_blood_pool)


## Сколько кусков сейчас на сцене.
func gore_live() -> int:
	return _pool_live(_gore_pool)


## Сколько живых тел в этом пуле.
func _pool_live(pool: Node) -> int:
	if pool == null:
		return 0
	var live: Variant = pool.get("_live")
	if live is Array:
		return (live as Array).size()
	return 0


## Искра попадания по материалу.
func impact(place: Vector3, kind: StringName) -> void:
	var color := Color(0.72, 0.7, 0.64)
	match kind:
		&"metal", &"block":
			color = Color(0.82, 0.9, 1.0)
		&"wood":
			color = Color(0.62, 0.4, 0.18)
		&"barrel":
			color = Color(0.5, 0.36, 0.16)
		&"enemy":
			color = Config.BULLET_COLOR
	_burst(_fx_pool, &"spark", place, color, 2, Config.FX_LIFETIME)


## Пачка искр или крови в точке.
func _burst(
	pool: Node,
	kind: StringName,
	place: Vector3,
	color: Color,
	count: int,
	life: float,
) -> void:
	for _i: int in count:
		var impulse := Vector3(
			randf_range(-1.0, 1.0),
			randf_range(0.5, 2.0),
			randf_range(-1.0, 1.0),
		)
		_play(pool, kind, place, color, impulse, life)


## Запускает одну вспышку из пула.
func _play(
	pool: Node,
	kind: StringName,
	place: Vector3,
	color: Color,
	impulse: Vector3,
	life: float,
) -> void:
	if pool == null:
		return
	if pool == _fx_pool and _quality <= 0:
		return
	var fx := pool.call("acquire") as Node
	if fx == null:
		return
	if pool == _fx_pool:
		_spark_spawns += 1
	fx.call("launch", kind, place, color, impulse, life)


## Один расчёт взрыва: цели, радиус, спад, укрытия, бочки.
## Линии защиты считаются до урона укрытиям: сломанный этим взрывом ящик всё равно режет.
func _detonate(
	place: Vector3,
	source: Node,
	enemy_damage: int,
	radius: float,
	player_damage: int,
	cover_damage: int,
	chain_radius: float,
	scale_player: bool,
	hit_stop: bool,
) -> void:
	_burst(_debris_pool, &"chunk", place, Config.COVER_COLOR_BROKEN, 3, Config.DEBRIS_LIFETIME)
	var cam = _rig()
	if cam != null:
		cam.add_shake(Config.SHAKE_BLAST)
	_blast_depth += 1
	blast_ray_capped = false
	var world := get_viewport().get_world_3d()
	if world == null:
		_blast_depth -= 1
		return
	var space := world.direct_space_state
	var skip: Array[RID] = []
	if source is CollisionObject3D:
		skip.append((source as CollisionObject3D).get_rid())
	var actors := _blast_query(space, place, radius, Config.LAYER_PLAYER | Config.LAYER_ENEMY, skip)
	if actors.size() > Config.BLAST_RAY_CAP:
		blast_ray_capped = true
		actors = actors.slice(0, Config.BLAST_RAY_CAP)
	for actor: CollisionObject3D in actors:
		if actor == source or not is_instance_valid(actor):
			continue
		var factor := _blast_factor(space, place, actor.global_position, skip)
		if actor.is_in_group(&"player"):
			if player_damage <= 0:
				continue
			var hit := int(round(float(player_damage) * factor))
			if hit <= 0:
				continue
			var src := "взрыв" if scale_player else "свой взрыв"
			actor.call("take_damage", hit, src)
			continue
		if not actor.has_method(&"take_damage") and not actor.has_method(&"hurt"):
			continue
		_note_blast(actor)
		_hurt_enemy(actor, place, radius, enemy_damage, factor)
		_ignite_blast(actor, source)
	var cover_reach := chain_radius if chain_radius > 0.0 else radius
	var covers := _blast_query(space, place, cover_reach, Config.LAYER_COVER, skip)
	for cover: CollisionObject3D in covers:
		if not is_instance_valid(cover) or cover == source:
			continue
		var hp_v: Variant = cover.get(&"hp")
		if hp_v != null and int(hp_v) <= 0:
			continue
		if not cover.has_method(&"take_damage"):
			continue
		if cover.get(&"explosive") == true:
			cover.call(&"take_damage", Config.BARREL_HP + Config.BARREL_PLATE_HP)
		else:
			cover.call(&"take_damage", cover_damage)
	for node in get_tree().get_nodes_in_group(&"hazards"):
		var hazard := node as Node
		if hazard == null or hazard == source or not hazard.has_method(&"take_damage"):
			continue
		if hazard.is_in_group(&"covers"):
			continue
		var body := hazard as Node3D
		if body == null or not _near(body, place, radius):
			continue
		hazard.call(&"take_damage", enemy_damage)
	_blast_depth -= 1
	_speak_blast(place, source)
	if cam != null:
		cam.bump_glow()
		if hit_stop:
			cam.hit_stop()
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null and hud.has_method(&"flash_chroma"):
		hud.call(&"flash_chroma")
	_hear_blast(place, _is_player_noise(source))


## Тела слоя в сфере. Ближние первые. Без групп.
func _blast_query(
	space: PhysicsDirectSpaceState3D,
	place: Vector3,
	radius: float,
	mask: int,
	skip: Array[RID],
) -> Array[CollisionObject3D]:
	var found: Array[CollisionObject3D] = []
	if space == null or radius <= 0.0:
		return found
	if _blast_sphere == null:
		_blast_sphere = SphereShape3D.new()
	_blast_sphere.radius = radius
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _blast_sphere
	params.transform = Transform3D(Basis(), place)
	params.collision_mask = mask
	params.exclude = skip
	params.collide_with_areas = false
	params.collide_with_bodies = true
	var hits: Array[Dictionary] = space.intersect_shape(params, Config.BLAST_RAY_CAP + 8)
	var seen: Dictionary = { }
	for hit: Dictionary in hits:
		var body := hit.get("collider") as CollisionObject3D
		if body == null or seen.has(body.get_rid()):
			continue
		seen[body.get_rid()] = true
		found.append(body)
	found.sort_custom(
		func(a: CollisionObject3D, b: CollisionObject3D) -> bool:
			return a.global_position.distance_squared_to(place) < b \
					.global_position \
					.distance_squared_to(place),
	)
	return found


## Стена мира гасит взрыв. Каждый слой укрытия на линии — ×0,5.
func _blast_factor(
	space: PhysicsDirectSpaceState3D,
	from: Vector3,
	to: Vector3,
	skip: Array[RID],
) -> float:
	if space == null:
		return 1.0
	var eye_from := from
	var eye_to := to
	eye_from.y = Config.ENEMY_EYE_HEIGHT
	eye_to.y = Config.ENEMY_EYE_HEIGHT
	if eye_from.distance_squared_to(eye_to) < Config.AIM_RAY_EPSILON:
		return 1.0
	var wall := PhysicsRayQueryParameters3D.create(eye_from, eye_to)
	wall.collision_mask = Config.LAYER_WORLD
	wall.exclude = skip
	wall.hit_from_inside = true
	wall.collide_with_bodies = true
	var wall_hit := space.intersect_ray(wall)
	if not wall_hit.is_empty():
		return 0.0
	var factor := 1.0
	var exclude: Array[RID] = skip.duplicate()
	for _layer: int in Config.BLAST_COVER_LAYERS:
		var ray := PhysicsRayQueryParameters3D.create(eye_from, eye_to)
		ray.collision_mask = Config.LAYER_COVER
		ray.exclude = exclude
		ray.hit_from_inside = true
		ray.collide_with_bodies = true
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			break
		var blocker := hit.get("collider") as CollisionObject3D
		if blocker == null:
			break
		exclude.append(blocker.get_rid())
		factor *= 0.5
	var CoverKit := preload("res://scripts/world/cover/cover_kit.gd")
	var roof_from: Node = CoverKit.roof_over(get_tree(), from)
	var roof_to: Node = CoverKit.roof_over(get_tree(), to)
	if roof_to != null and roof_to != roof_from:
		factor *= 0.5
	return factor


## Снимает здоровье врагу от взрыва. Спад к краю, затем укрытия на линии.
func _hurt_enemy(
	enemy: Node3D,
	place: Vector3,
	radius: float,
	damage: int,
	factor: float = 1.0,
) -> void:
	if factor <= 0.0:
		return
	var span := 0.0
	if radius > 0.0:
		span = clampf(enemy.global_position.distance_to(place) / radius, 0.0, 1.0)
	var raw := maxi(1, int(round(float(damage) * lerpf(1.0, 0.3, span))))
	var dealt := int(round(float(raw) * factor))
	if dealt <= 0:
		return
	var travel := enemy.global_position - place
	if enemy.has_method(&"hurt"):
		enemy.call(&"hurt", dealt, &"blast", travel)
	elif enemy.has_method(&"take_damage"):
		enemy.call(&"take_damage", dealt)


## Сообщает стрелку, что рядом рвануло: шанс коробки.
func _note_blast(enemy: Node) -> void:
	if enemy.has_method(&"note_blast"):
		enemy.call(&"note_blast")


## Поджигает тех, кто в радиусе огненного взрыва.
func _ignite_blast(enemy: Node, source: Node) -> void:
	if source == null or int(enemy.get(&"hp")) <= 0:
		return
	if source.get(&"incendiary") != true:
		return
	Harm.ignite(enemy)


## Тела в радиусе точки.
func _near(body: Node3D, place: Vector3, radius: float) -> bool:
	return body.global_position.distance_to(place) <= radius


## Камера сцены из контекста. Пусто, если сцены нет.
func _rig() -> Variant:
	if SceneContext.current == null:
		return null
	return SceneContext.current.rig
