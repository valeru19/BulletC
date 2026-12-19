## Слушает шину сцены. Одна общая вспышка у дула и одна гильза на выстрел.
## Искры и обломки — сетки из пула со своей скоростью, без твёрдых тел.
## Этап 26, 1.3: кровь/расчленение (blood/gore) — тот же пул, но без таймера жизни,
## живут до вытеснения самым новым следом при переполнении лимита (см. fx.gd).
## Док: docs/DESIGN_BIBLE.md › 9. Кровь; docs/IMPLEMENTED.md › Эффекты
extends Node

const Config := preload("res://scripts/data/config.gd")
const Relics := preload("res://scripts/data/relics.gd")
const FxScript := preload("res://scripts/fx/fx.gd")
const PoolScript := preload("res://scripts/combat/pool.gd")
const Harm := preload("res://scripts/combat/harm.gd")

var _quality: int = 1
var _spark_spawns: int = 0
var _fx_pool: Node
var _casing_pool: Node
var _debris_pool: Node
var _decal_pool: Node
var _blood_pool: Node
var _gore_pool: Node
var _muzzle: OmniLight3D
var _muzzle_time: float = 0.0
## Счётчик, не bool: цепная детонация бочек вызывает explode() изнутри explode()
## (через cover.gd), вложенный вызов не должен сбросить флаг раньше внешнего.
var _blast_depth: int = 0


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
	_muzzle.light_energy = Config.MUZZLE_LIGHT_ENERGY * clampf(_muzzle_time / Config.MUZZLE_LIGHT_TIME, 0.0, 1.0)


## Взрыв с заданным радиусом и уроном.
func explode_tuned(place: Vector3, source: Node, radius: float, damage: int, cover_damage: int) -> void:
	_burst(_debris_pool, &"chunk", place, Config.COVER_COLOR_BROKEN, 3, Config.DEBRIS_LIFETIME)
	var scene := get_tree().current_scene
	if scene != null and scene.has_method(&"add_shake"):
		scene.call("add_shake", Config.SHAKE_BLAST)
	_blast_depth += 1
	_hurt_tuned(place, source, radius, damage, cover_damage)
	_blast_depth -= 1
	_speak(&"explode")
	if scene != null and scene.has_method(&"bump_glow"):
		scene.call(&"bump_glow")
	if scene != null and scene.has_method(&"hit_stop"):
		scene.call(&"hit_stop")
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null and hud.has_method(&"flash_chroma"):
		hud.call(&"flash_chroma")
	_hear_blast(place)


## Обычный взрыв гранаты.
func explode(place: Vector3, source: Node, scale: float = 1.0) -> void:
	_burst(_debris_pool, &"chunk", place, Config.COVER_COLOR_BROKEN, 3, Config.DEBRIS_LIFETIME)
	var scene := get_tree().current_scene
	if scene != null and scene.has_method(&"add_shake"):
		scene.call("add_shake", Config.SHAKE_BLAST)
	_blast_depth += 1
	_hurt_radius(place, source, scale)
	_blast_depth -= 1
	_speak(&"explode")
	if scene != null and scene.has_method(&"bump_glow"):
		scene.call(&"bump_glow")
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null and hud.has_method(&"flash_chroma"):
		hud.call(&"flash_chroma")
	_hear_blast(place)


## Шум взрыва для ночного слуха.
func _hear_blast(place: Vector3) -> void:
	var night := get_tree().get_first_node_in_group(&"night")
	if night != null:
		night.call(&"hear_blast", place)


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


## Вспышка дула на выстреле.
func _on_shot(is_ap: bool, place: Vector3, direction: Vector3) -> void:
	var color: Color = Config.BULLET_COLOR if is_ap else Config.RAW_BULLET_COLOR
	_muzzle.global_position = place
	_muzzle.light_color = color
	_muzzle_time = Config.MUZZLE_LIGHT_TIME
	var side := direction.cross(Vector3.UP)
	if side.length_squared() < Config.AIM_RAY_EPSILON:
		side = Vector3.RIGHT
	_play(_casing_pool, &"casing", place, Config.RAW_BULLET_COLOR, side.normalized() * 1.5 + Vector3.UP, Config.CASING_LIFETIME)
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	var gun := &"rifle"
	if weapon != null:
		gun = StringName(weapon.call(&"active_gun"))
	var row := Relics.feel(gun)
	var shake := float(row.get("shake", Config.SHAKE_SHOT))
	var scene := get_tree().current_scene
	if scene != null and scene.has_method(&"add_shake"):
		scene.call("add_shake", shake)
	if scene != null and scene.has_method(&"add_kick"):
		scene.call("add_kick", -direction, float(row.get("cam", shake)))
	_speak(&"shot", gun)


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
		_play(_decal_pool, &"decal", place + Vector3(0.0, 0.04, 0.0), color, Vector3.ZERO, Config.DECAL_LIFETIME * 0.35)
		var label := String(victim)
		if label == "elite" or label.begins_with("boss_") or label.begins_with("mini_"):
			var scene := get_tree().current_scene
			if scene != null and scene.has_method(&"micro_slow"):
				scene.call(&"micro_slow")
	if victim == &"player":
		var hud := get_tree().get_first_node_in_group(&"hud")
		if hud != null:
			hud.call("pulse_damage")
		var player := get_tree().get_first_node_in_group(&"player")
		if player != null:
			player.call("add_aim_shake", Config.SUPPRESS_SHAKE)


## Кровь и куски на смерти.
func _on_kill(kind: StringName, place: Vector3, by_ap: bool) -> void:
	var color := Config.RUNNER_COLOR
	if kind == &"shooter" or kind == &"grenadier":
		color = Config.SHOOTER_COLOR
	_burst(_debris_pool, &"chunk", place, color, 3, Config.DEBRIS_LIFETIME)
	_play(_blood_pool, &"blood", place + Vector3(0.0, 0.015, 0.0), Config.BLOOD_COLOR, Vector3.ZERO, 0.0)
	var stop := 0.04
	var gun := &"rifle"
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null:
		gun = StringName(weapon.call(&"active_gun"))
		if weapon.has_meta(&"scoring_gun"):
			gun = StringName(weapon.get_meta(&"scoring_gun"))
		stop = float(Relics.feel(gun).get("stop", 0.04))
	## Этап 26, 1.3: расчленение — дробовик в упор и взрыв гранаты. Дистанцию дробовика
	## отдельно не меряем (сам дробовик эффективен только вблизи) — упрощение, допущение.
	if gun == &"shotgun" or _blast_depth > 0:
		_burst(_gore_pool, &"gore", place, Config.BLOOD_COLOR, 3, 0.0)
	var label := String(kind)
	if label.begins_with("boss_"):
		stop += 0.02
	elif label.begins_with("mini_") or label == "elite":
		stop += 0.012
	var scene := get_tree().current_scene
	if scene != null and scene.has_method(&"hit_stop"):
		scene.call("hit_stop", stop)
	_speak(&"kill")


## Обломки сломанного укрытия.
func _on_cover(place: Vector3) -> void:
	_burst(_debris_pool, &"chunk", place, Config.COVER_COLOR, 3, Config.DEBRIS_LIFETIME)
	_play(_decal_pool, &"decal", place + Vector3(0.0, 0.05, 0.0), Config.COVER_COLOR_BROKEN, Vector3.ZERO, Config.DECAL_LIFETIME)
	var scene := get_tree().current_scene
	if scene != null and scene.has_method(&"add_shake"):
		scene.call("add_shake", Config.SHAKE_BREAK)


## След на стене от пули.
func mark_wall(place: Vector3, normal: Vector3) -> void:
	_play(_decal_pool, &"decal", place + normal * 0.05, Config.WALL_COLOR.lightened(0.2), Vector3.ZERO, Config.DECAL_LIFETIME)


## Просит звук у узла звука.
func _speak(method: StringName, arg: Variant = null) -> void:
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound == null:
		return
	if arg == null:
		sound.call(method)
	else:
		sound.call(method, arg)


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


## Искра попадания.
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
func _burst(pool: Node, kind: StringName, place: Vector3, color: Color, count: int, life: float) -> void:
	for _i: int in count:
		var impulse := Vector3(randf_range(-1.0, 1.0), randf_range(0.5, 2.0), randf_range(-1.0, 1.0))
		_play(pool, kind, place, color, impulse, life)


## Запускает одну вспышку из пула.
func _play(pool: Node, kind: StringName, place: Vector3, color: Color, impulse: Vector3, life: float) -> void:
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


## Взрыв с заданным радиусом бьёт тела вокруг.
func _hurt_tuned(place: Vector3, source: Node, radius: float, damage: int, cover_damage: int) -> void:
	# Player launcher is the only caller. Relics tune that blast the same way as a bullet.
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		damage = int(board.call(&"tune_damage", damage, false))
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player != null and player != source and _near(player, place, radius):
		var self_hit := int(Relics.gun(&"launcher").get("self_damage", Config.BLAST_PLAYER_DAMAGE))
		player.call("take_damage", self_hit, "взрыв")
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node3D
		if enemy == null or enemy == source or not enemy.has_method(&"take_damage"):
			continue
		if not _near(enemy, place, radius):
			continue
		_note_blast(enemy)
		_hurt_enemy(enemy, place, radius, damage)
		_ignite_blast(enemy, source)
	for node in get_tree().get_nodes_in_group(&"covers"):
		var cover := node as Node3D
		if cover == null or cover == source or not _near(cover, place, radius):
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
		hazard.call(&"take_damage", damage)


## Снимает здоровье врагу от взрыва.
func _hurt_enemy(enemy: Node3D, place: Vector3, radius: float, damage: int) -> void:
	var span := 0.0
	if radius > 0.0:
		span = clampf(enemy.global_position.distance_to(place) / radius, 0.0, 1.0)
	var dealt := maxi(1, int(round(float(damage) * lerpf(1.0, 0.3, span))))
	var travel := enemy.global_position - place
	if enemy.has_method(&"hurt"):
		enemy.call(&"hurt", dealt, &"blast", travel)
	elif enemy.has_method(&"take_damage"):
		enemy.call(&"take_damage", dealt)


## Радиус этого взрыва.
func _hurt_radius(place: Vector3, source: Node, scale: float) -> void:
	var radius := Config.BLAST_RADIUS * scale
	var chain := Config.BARREL_CHAIN_RADIUS * scale
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player != null and player != source and _near(player, place, radius):
		player.call("take_damage", Config.BLAST_PLAYER_DAMAGE, "взрыв")
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node3D
		if enemy == null or enemy == source or not _near(enemy, place, radius):
			continue
		_note_blast(enemy)
		_hurt_enemy(enemy, place, radius, Config.BLAST_DAMAGE)
		_ignite_blast(enemy, source)
	for node in get_tree().get_nodes_in_group(&"covers"):
		var cover := node as Node3D
		if cover == null or cover == source or not _near(cover, place, chain):
			continue
		if cover.get(&"explosive") == true:
			cover.call("take_damage", Config.BARREL_HP + Config.BARREL_PLATE_HP)
		else:
			cover.call("take_damage", 1)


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
