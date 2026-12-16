## Слушает шину сцены. Одна общая вспышка у дула и одна гильза на выстрел.
## Искры и обломки — сетки из пула со своей скоростью, без твёрдых тел.
extends Node

const Config := preload("res://scripts/data/config.gd")
const FxScript := preload("res://scripts/fx/fx.gd")
const PoolScript := preload("res://scripts/combat/pool.gd")

var _fx_pool: Node
var _casing_pool: Node
var _debris_pool: Node
var _decal_pool: Node
var _muzzle: OmniLight3D
var _muzzle_time: float = 0.0


func _ready() -> void:
	add_to_group(&"effects")
	_fx_pool = _make_pool(&"FxPool", Config.FX_POOL_LIMIT)
	_casing_pool = _make_pool(&"CasingPool", Config.CASING_POOL_LIMIT)
	_debris_pool = _make_pool(&"DebrisPool", Config.DEBRIS_POOL_LIMIT)
	_decal_pool = _make_pool(&"DecalPool", Config.DECAL_POOL_LIMIT)
	_fx_pool.call("prewarm", 8)
	_casing_pool.call("prewarm", 4)
	_debris_pool.call("prewarm", 4)
	_decal_pool.call("prewarm", 4)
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


func _process(delta: float) -> void:
	if _muzzle_time <= 0.0:
		return
	_muzzle_time -= delta
	_muzzle.light_energy = Config.MUZZLE_LIGHT_ENERGY * clampf(_muzzle_time / Config.MUZZLE_LIGHT_TIME, 0.0, 1.0)


func explode_tuned(place: Vector3, source: Node, radius: float, damage: int, cover_damage: int) -> void:
	_burst(_debris_pool, &"chunk", place, Config.COVER_COLOR_BROKEN, 3, Config.DEBRIS_LIFETIME)
	var scene := get_tree().current_scene
	if scene != null and scene.has_method(&"add_shake"):
		scene.call("add_shake", Config.SHAKE_BLAST)
	_hurt_tuned(place, source, radius, damage, cover_damage)
	_speak(&"explode")
	if scene != null and scene.has_method(&"bump_glow"):
		scene.call(&"bump_glow")
	if scene != null and scene.has_method(&"hit_stop"):
		scene.call(&"hit_stop")
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null and hud.has_method(&"flash_chroma"):
		hud.call(&"flash_chroma")


func explode(place: Vector3, source: Node, scale: float = 1.0) -> void:
	_burst(_debris_pool, &"chunk", place, Config.COVER_COLOR_BROKEN, 3, Config.DEBRIS_LIFETIME)
	var scene := get_tree().current_scene
	if scene != null and scene.has_method(&"add_shake"):
		scene.call("add_shake", Config.SHAKE_BLAST)
	_hurt_radius(place, source, scale)
	_speak(&"explode")
	if scene != null and scene.has_method(&"bump_glow"):
		scene.call(&"bump_glow")
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null and hud.has_method(&"flash_chroma"):
		hud.call(&"flash_chroma")


func _make_pool(pool_name: StringName, limit: int) -> Node:
	var pool := Node.new()
	pool.name = pool_name
	pool.set_script(PoolScript)
	add_child(pool)
	pool.call("setup", limit, _make_fx.bind(pool))
	return pool


func _make_fx(pool: Node) -> Node:
	var fx := Node3D.new()
	fx.set_script(FxScript)
	fx.set("pool", pool)
	pool.add_child(fx)
	return fx


func _on_shot(is_ap: bool, place: Vector3, direction: Vector3) -> void:
	var color: Color = Config.BULLET_COLOR if is_ap else Config.RAW_BULLET_COLOR
	_muzzle.global_position = place
	_muzzle.light_color = color
	_muzzle_time = Config.MUZZLE_LIGHT_TIME
	var side := direction.cross(Vector3.UP)
	if side.length_squared() < Config.AIM_RAY_EPSILON:
		side = Vector3.RIGHT
	_play(_casing_pool, &"casing", place, Config.RAW_BULLET_COLOR, side.normalized() * 1.5 + Vector3.UP, Config.CASING_LIFETIME)
	var scene := get_tree().current_scene
	if scene != null and scene.has_method(&"add_shake"):
		scene.call("add_shake", Config.SHAKE_SHOT if is_ap else Config.SHAKE_SHOT * 0.5)
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	var gun := &"rifle"
	if weapon != null:
		gun = StringName(weapon.call(&"active_gun"))
	_speak(&"shot", gun)


func _on_hit(victim: StringName, source: StringName, place: Vector3, _damage: int) -> void:
	var color := Config.BULLET_COLOR
	var kind: StringName = &"spark"
	if victim == &"cover":
		kind = &"chip"
		color = Config.COVER_COLOR
	elif source == &"enemy_bullet":
		color = Config.ENEMY_BULLET_COLOR
	_burst(_fx_pool, kind, place, color, 2, Config.FX_LIFETIME)
	if victim == &"cover":
		_speak(&"cover")
	elif source == &"player_bullet":
		_speak(&"hit")
		_play(_decal_pool, &"decal", place + Vector3(0.0, 0.04, 0.0), color, Vector3.ZERO, Config.DECAL_LIFETIME * 0.35)
	if victim == &"player":
		var hud := get_tree().get_first_node_in_group(&"hud")
		if hud != null:
			hud.call("pulse_damage")
		var player := get_tree().get_first_node_in_group(&"player")
		if player != null:
			player.call("add_aim_shake", Config.SUPPRESS_SHAKE)


func _on_kill(kind: StringName, place: Vector3, by_ap: bool) -> void:
	var color := Config.RUNNER_COLOR
	if kind == &"shooter" or kind == &"grenadier":
		color = Config.SHOOTER_COLOR
	_burst(_debris_pool, &"chunk", place, color, 3, Config.DEBRIS_LIFETIME)
	var heavy := by_ap or String(kind).begins_with("boss_") or String(kind).begins_with("mini_")
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null:
		var gun := String(weapon.call(&"active_gun"))
		if gun == "sniper" or gun == "shotgun" or gun == "launcher" or gun == "revolver":
			heavy = true
	if heavy:
		var scene := get_tree().current_scene
		if scene != null and scene.has_method(&"hit_stop"):
			scene.call("hit_stop")


func _on_cover(place: Vector3) -> void:
	_burst(_debris_pool, &"chunk", place, Config.COVER_COLOR, 3, Config.DEBRIS_LIFETIME)
	_play(_decal_pool, &"decal", place + Vector3(0.0, 0.05, 0.0), Config.COVER_COLOR_BROKEN, Vector3.ZERO, Config.DECAL_LIFETIME)
	var scene := get_tree().current_scene
	if scene != null and scene.has_method(&"add_shake"):
		scene.call("add_shake", Config.SHAKE_BREAK)


func mark_wall(place: Vector3, normal: Vector3) -> void:
	_play(_decal_pool, &"decal", place + normal * 0.05, Config.WALL_COLOR.lightened(0.2), Vector3.ZERO, Config.DECAL_LIFETIME)


func _speak(method: StringName, arg: Variant = null) -> void:
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound == null:
		return
	if arg == null:
		sound.call(method)
	else:
		sound.call(method, arg)


func _burst(pool: Node, kind: StringName, place: Vector3, color: Color, count: int, life: float) -> void:
	for _i: int in count:
		var impulse := Vector3(randf_range(-1.0, 1.0), randf_range(0.5, 2.0), randf_range(-1.0, 1.0))
		_play(pool, kind, place, color, impulse, life)


func _play(pool: Node, kind: StringName, place: Vector3, color: Color, impulse: Vector3, life: float) -> void:
	if pool == null:
		return
	var fx := pool.call("acquire") as Node
	if fx == null:
		return
	fx.call("launch", kind, place, color, impulse, life)


func _hurt_tuned(place: Vector3, source: Node, radius: float, damage: int, cover_damage: int) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player != null and player != source and _near(player, place, radius):
		player.call("take_damage", Config.BLAST_PLAYER_DAMAGE, "взрыв")
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node3D
		if enemy == null or enemy == source or not enemy.has_method(&"take_damage"):
			continue
		if not _near(enemy, place, radius):
			continue
		enemy.call(&"take_damage", damage)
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
		enemy.call("take_damage", Config.BLAST_DAMAGE)
	for node in get_tree().get_nodes_in_group(&"covers"):
		var cover := node as Node3D
		if cover == null or cover == source or not _near(cover, place, chain):
			continue
		if cover.get(&"explosive") == true:
			cover.call("take_damage", Config.BARREL_HP + Config.BARREL_PLATE_HP)
		else:
			cover.call("take_damage", 1)


func _near(body: Node3D, place: Vector3, radius: float) -> bool:
	return body.global_position.distance_to(place) <= radius
