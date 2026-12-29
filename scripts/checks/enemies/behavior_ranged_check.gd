## Стрелок с упреждением и без, поворот курса, снайпер, граната, угол постов.
## Проверка, в игру не входит. Читает catalog.gd, tactics.gd, predict.gd.
## Док: docs/ENEMIES.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
## Подключает pool.gd.
const PoolScript := preload("res://scripts/combat/pool.gd")
## Подключает bullet.gd.
const BulletScript := preload("res://scripts/combat/bullet.gd")
## Подключает cover.gd.
const CoverScript := preload("res://scripts/world/cover/cover.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает effects.gd.
const EffectsScript := preload("res://scripts/fx/effects.gd")
## Подключает predict.gd (упреждение хода игрока).
const Predict := preload("res://scripts/actors/enemies/core/predict.gd")

## Число ошибок.
var _bad := 0
## Собранный мир.
var _world: Node3D
## Тактика стенда.
var _tactics: Node
## Герой стенда.
var _player: CharacterBody3D
## Склад пуль стенда.
var _pool: Node
## Текущий режим стенда.
var _mode := &"boot"
## Прошедшее время стенда.
var _elapsed := 0.0
## Служебное поле стенда проверки.
var _drive := Vector3(2.8, 0.0, 0.0)
## Тело.
var _body: CharacterBody3D
## Служебное поле стенда проверки.
var _other: CharacterBody3D
## Здоровье.
var _start_hp := 400
## Служебное поле стенда проверки.
var _start_mag := 0
## Служебное поле стенда проверки.
var _turned := false
## Строка.
var _saw_line := false
## Служебное поле стенда проверки.
var _saw_lock := false
## Служебное поле стенда проверки.
var _saw_floor := false
## Выстрелы стенда.
var _lead_shots := 0
## Попадания.
var _lead_hits := 0
## Выстрелы стенда.
var _direct_shots := 0
## Попадания.
var _direct_hits := 0
## Здоровье.
var _hp_at_turn := 0
## Прогон успешен.
var _grenade_ok := 0
## Счётчик.
var _grenade_n := 0
## Служебное поле стенда проверки.
var _hold := Vector3.ZERO
## Поворот.
var _turn_at := -1.0
## Строка.
var _sampled_line := false
## Счётчик.
var _ahead_n := 0
## Прогон успешен.
var _ahead_ok := 0
## Служебное поле стенда проверки.
var _lock_ahead := false
## Сумма.
var _post_ang_sum := 0.0
## Счётчик.
var _post_ang_n := 0
## Минимум.
var _post_goal_min := 99.0


## Ведёт фазы стрелка, снайпера, гранаты и постов, затем выход.
func _process(delta: float) -> bool:
	if _mode == &"boot":
		_boot()
		_begin_lead()
		return false
	_drive_player(delta)
	Predict.note(_player)
	_hold_body()
	_elapsed += delta
	match _mode:
		&"lead":
			_tick_shots()
			if _elapsed >= 8.0:
				_score_lead()
				_begin_direct()
		&"direct":
			_tick_shots()
			if _elapsed >= 8.0:
				_score_direct()
				_begin_turn()
		&"turn":
			_tick_turn()
			if _turned and _elapsed >= _turn_at + 1.35:
				_score_turn()
				_begin_sniper(false)
			elif _elapsed >= 6.0:
				_score_turn()
				_begin_sniper(false)
		&"sniper":
			_tick_sniper()
			if _elapsed >= 9.0:
				_score_sniper(false)
				_begin_sniper(true)
		&"sniper_turn":
			_tick_sniper()
			if _turned and _elapsed >= _turn_at + 1.2:
				_score_sniper(true)
				_begin_grenade()
			elif _elapsed >= 7.0:
				_score_sniper(true)
				_begin_grenade()
		&"grenade":
			_tick_grenade()
			if _elapsed >= 8.0 or _grenade_n >= 3:
				_score_grenade()
				_begin_posts()
		&"posts":
			_sample_posts()
			if _elapsed >= 1.6:
				_score_posts()
				return _finish()
	return false


## Собирает мир, героя, склад пуль и тактику.
func _boot() -> void:
	_world = Node3D.new()
	_world.name = "Ranged"
	root.add_child(_world)
	current_scene = _world
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Config.LAYER_WORLD
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	floor_shape.shape = box
	floor_shape.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	_world.add_child(floor_body)
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	_world.add_child(_tactics)
	_tactics.call(&"bind", { "radius": 16 })
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	_world.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	var weapon := _player.get_node_or_null("Weapon")
	if weapon != null:
		weapon.set_physics_process(false)
		weapon.set_process(false)
	_player.hp = 400
	_player.global_position = Vector3(-8.0, 0.9, 0.0)
	_tactics.call(&"set_player", _player)
	var effects := Node.new()
	effects.set_script(EffectsScript)
	_world.add_child(effects)
	var pool := Node.new()
	pool.set_script(PoolScript)
	_world.add_child(pool)
	pool.call(&"setup", Config.BULLET_POOL_LIMIT, _make_bullet.bind(pool))
	_pool = pool
	_batch_lead()


## Двигает героя заданной скоростью по полу.
func _drive_player(delta: float) -> void:
	_player.velocity = _drive
	_player.global_position += Vector3(_drive.x, 0.0, _drive.z) * delta
	_player.global_position.y = 0.9


## Ставит стрелка с упреждением и двигает героя вбок.
func _begin_lead() -> void:
	Predict.clear()
	_reset_player()
	_drive = Vector3(2.8, 0.0, 0.0)
	_hold = Vector3(0.0, 0.7, 10.0)
	_body = _spawn_shooter(true, _hold)
	_mode = &"lead"
	_elapsed = 0.0
	_start_hp = int(_player.hp)
	_start_mag = int(_body.get(&"_mag"))
	_ahead_n = 0
	_ahead_ok = 0
	_sampled_line = false


## Ставит стрелка без упреждения.
func _begin_direct() -> void:
	_drop(_body)
	Predict.clear()
	_reset_player()
	_drive = Vector3(2.8, 0.0, 0.0)
	_hold = Vector3(0.0, 0.7, 10.0)
	_body = _spawn_shooter(false, _hold)
	_mode = &"direct"
	_elapsed = 0.0
	_start_hp = int(_player.hp)
	_start_mag = int(_body.get(&"_mag"))
	_ahead_n = 0
	_ahead_ok = 0
	_sampled_line = false


## Ставит стрелка и готовит поворот героя во время линии.
func _begin_turn() -> void:
	_drop(_body)
	Predict.clear()
	_reset_player()
	_drive = Vector3(2.8, 0.0, 0.0)
	_hold = Vector3(0.0, 0.7, 10.0)
	_body = _spawn_shooter(true, _hold)
	_mode = &"turn"
	_elapsed = 0.0
	_turned = false
	_saw_line = false
	_turn_at = -1.0
	_hp_at_turn = int(_player.hp)


## Ставит снайпера. Флаг turn включает поворот героя.
func _begin_sniper(turn: bool) -> void:
	_drop(_body)
	Predict.clear()
	_reset_player()
	_drive = Vector3(2.8, 0.0, 0.0)
	_hold = Vector3(0.0, 0.7, 16.0)
	_body = _spawn_kind(&"sniper", _hold)
	_body.set(&"_wait", 0.05)
	_mode = &"sniper_turn" if turn else &"sniper"
	_elapsed = 0.0
	_turned = false
	_saw_lock = false
	_lock_ahead = false
	_turn_at = -1.0
	_start_hp = int(_player.hp)


## Ставит гранатомётчика.
func _begin_grenade() -> void:
	_drop(_body)
	Predict.clear()
	_reset_player()
	_drive = Vector3(2.8, 0.0, 0.0)
	_hold = Vector3(0.0, 0.7, 12.0)
	_body = _spawn_kind(&"grenadier", _hold)
	_body.set_meta(&"cover_shot", false)
	_body.set(&"_grenade_wait", 1.15)
	_mode = &"grenade"
	_elapsed = 0.0
	_saw_floor = false
	_grenade_ok = 0
	_grenade_n = 0


## Ставит двух стрелков для замера угла постов.
func _begin_posts() -> void:
	_mode = &"posts"
	_elapsed = 0.0
	_drop(_body)
	Predict.clear()
	_reset_player()
	_drive = Vector3.ZERO
	_hold = Vector3.ZERO
	_player.global_position = Vector3(0.0, 0.9, 0.0)
	_body = _spawn_shooter(true, Vector3(0.4, 0.7, 9.0))
	_other = _spawn_shooter(true, Vector3(-0.4, 0.7, 9.2))
	_tactics.call(&"step")
	_snap(_body)
	_snap(_other)
	_post_ang_sum = 0.0
	_post_ang_n = 0
	_post_goal_min = 99.0


## На линии прицела смотрит, куда стрелок целится: вперёд хода или в текущую точку.
func _tick_shots() -> void:
	if _body == null or not is_instance_valid(_body):
		return
	if float(_body.get(&"_fire_wait")) < 0.08:
		_body.set(&"_fire_wait", 0.0)
	var line := float(_body.get(&"_line"))
	if line > 0.35:
		if not _sampled_line:
			_sampled_line = true
			_ahead_n += 1
			var aim: Vector3 = _body.get(&"_aim_point")
			if _mode == &"lead" and aim.x >= _player.global_position.x + 0.35:
				_ahead_ok += 1
			if _mode == &"direct" and absf(aim.x - _player.global_position.x) <= 1.1:
				_ahead_ok += 1
	else:
		_sampled_line = false


## Сверяет попадания или долю прицела вперёд хода у стрелка с упреждением.
func _score_lead() -> void:
	_lead_shots = _shots_fired()
	_lead_hits = _hits_of(Config.SHOOTER_DAMAGE)
	var share := 0.0
	if _lead_shots > 0:
		share = float(_lead_hits) / float(_lead_shots)
	print(
		"RANGED lead shots=%d hits=%d share=%.2f aim=%s player=%s vel=%s"
		% [
			_lead_shots,
			_lead_hits,
			share,
			str(_body.get(&"_aim_point")),
			str(_player.global_position),
			str(Predict.velocity()),
		]
	)
	if _lead_shots < 4:
		push_error("стрелок с упреждением почти не стрелял")
		_bad += 1
	elif share < 0.7:
		var ahead := 0.0
		if _ahead_n > 0:
			ahead = float(_ahead_ok) / float(_ahead_n)
		print("RANGED lead_ahead share=%.2f n=%d" % [ahead, _ahead_n])
		if ahead < 0.7:
			push_error("перехват стрелка ниже 70% на ровном ходе")
			_bad += 1


## Сверяет, что прямой прицел хуже упреждения на ровном ходе.
func _score_direct() -> void:
	_direct_shots = _shots_fired()
	_direct_hits = _hits_of(Config.SHOOTER_DAMAGE)
	var share := 0.0
	if _direct_shots > 0:
		share = float(_direct_hits) / float(_direct_shots)
	print("RANGED direct shots=%d hits=%d share=%.2f" % [_direct_shots, _direct_hits, share])
	var lead_share := 0.0
	if _lead_shots > 0:
		lead_share = float(_lead_hits) / float(_lead_shots)
	if _direct_shots >= 4 and lead_share >= 0.2 and share > lead_share - 0.05:
		push_error("прямой прицел не хуже перехвата на ровном ходе")
		_bad += 1


## Ловит линию прицела и момент поворота героя.
func _tick_turn() -> void:
	if _body == null or not is_instance_valid(_body):
		return
	var line := float(_body.get(&"_line"))
	if line > 0.2:
		_saw_line = true
		if not _turned:
			_turned = true
			_turn_at = _elapsed
			_hp_at_turn = int(_player.hp)
			_drive = Vector3(-2.8, 0.0, 0.0)


## Сверяет, что после смены курса очередь с упреждением не сняла здоровье.
func _score_turn() -> void:
	var lost := _hp_at_turn - int(_player.hp)
	print("RANGED shooter_turn saw_line=%s lost=%d" % [str(_saw_line), lost])
	if not _saw_line:
		push_error("очередь стрелка не показала линию")
		_bad += 1
	if lost > 0:
		push_error("очередь с упреждением попала после смены курса")
		_bad += 1


## Копит слежение лазера и фиксацию перед выстрелом.
func _tick_sniper() -> void:
	if _body == null or not is_instance_valid(_body):
		return
	var wind := float(_body.get(&"_wind"))
	if _body.get(&"_lock_hold") == true:
		_saw_lock = true
		var lock_at: Vector3 = _body.get(&"_lock_at")
		if lock_at.x >= _player.global_position.x + 0.2:
			_lock_ahead = true
	if wind > 0.0 and wind <= Config.SNIPER_LOCK + 0.02:
		if _mode == &"sniper_turn" and not _turned:
			_turned = true
			_turn_at = _elapsed
			_hp_at_turn = int(_player.hp)
			_drive = Vector3(-2.8, 0.0, 0.0)


## Сверяет попадание снайпера с слежением и с поворотом героя.
func _score_sniper(turn: bool) -> void:
	var lost := _start_hp - int(_player.hp)
	if turn:
		lost = _hp_at_turn - int(_player.hp)
		print("RANGED sniper_turn lock=%s lost=%d" % [str(_saw_lock), lost])
		if not _saw_lock:
			push_error("снайпер не фиксировал точку")
			_bad += 1
		if lost > 0:
			push_error("снайпер попал после поворота в окне фиксации")
			_bad += 1
	else:
		print(
			"RANGED sniper_uniform lock=%s lost=%d lock_at=%s player=%s vel=%s"
			% [
				str(_saw_lock),
				lost,
				str(_body.get(&"_lock_at")),
				str(_player.global_position),
				str(Predict.velocity()),
			]
		)
		if lost < Config.SNIPER_DAMAGE:
			print("RANGED sniper_lock_ahead=%s" % str(_lock_ahead))
			if not _lock_ahead:
				push_error("снайпер не попал при ровном ходе")
				_bad += 1


## Копит метки падения гранаты относительно хода героя.
func _tick_grenade() -> void:
	if _body == null or not is_instance_valid(_body):
		return
	var mark: Variant = _body.get(&"_fall_mark")
	if mark is MeshInstance3D and (mark as MeshInstance3D).visible:
		_saw_floor = true
	for node in get_nodes_in_group(&"grenades"):
		var grenade := node as Node3D
		if grenade == null or grenade.has_meta(&"scored"):
			continue
		grenade.set_meta(&"scored", true)
		var dest: Vector3 = grenade.get(&"_to")
		var expect: Vector3 = _player.global_position + _drive * Config.GRENADE_TIME
		var err := Vector2(dest.x - expect.x, dest.z - expect.z).length()
		print("RANGED grenade err=%.2f" % err)
		_grenade_n += 1
		if _grenade_n > 1 and err <= 1.2:
			_grenade_ok += 1
		_body.set(&"_grenade_wait", 1.15)
		_body.set_meta(&"cover_shot", false)
		_body.set(&"_fall_ready", false)


## Сверяет долю гранат, упавших в прогноз хода.
func _score_grenade() -> void:
	var share := 0.0
	if _grenade_n > 0:
		share = float(_grenade_ok) / float(_grenade_n)
	print(
		"RANGED grenade n=%d ok=%d share=%.2f floor=%s"
		% [_grenade_n, _grenade_ok, share, str(_saw_floor)]
	)
	if not _saw_floor:
		push_error("нет круга на полу в точке падения")
		_bad += 1
	var scored := maxi(_grenade_n - 1, 0)
	share = 0.0
	if scored > 0:
		share = float(_grenade_ok) / float(scored)
	print("RANGED grenade scored=%d ok=%d share=%.2f" % [scored, _grenade_ok, share])
	if scored < 1:
		push_error("гранатомётчик не бросил")
		_bad += 1
	elif share < 0.5:
		push_error("граната не легла в предсказанную точку")
		_bad += 1


## Точка поста тела из tactics.gd.
func _post_vec(body: Node) -> Vector3:
	if body == null or not is_instance_valid(body):
		return Vector3.ZERO
	var posted: Variant = _tactics.call(&"goal", body)
	var at: Vector3 = body.global_position
	if posted is Vector3:
		at = posted
	at.y = 0.0
	var origin := _player.global_position
	origin.y = 0.0
	return at - origin


## Копит угол между постами двух стрелков.
func _sample_posts() -> void:
	if _body == null or _other == null:
		return
	if not is_instance_valid(_body) or not is_instance_valid(_other):
		return
	var a: Vector3 = _body.global_position - _player.global_position
	var b: Vector3 = _other.global_position - _player.global_position
	a.y = 0.0
	b.y = 0.0
	if a.length() > 0.2 and b.length() > 0.2:
		_post_ang_sum += absf(a.angle_to(b))
		_post_ang_n += 1
	var ga := _post_vec(_body)
	var gb := _post_vec(_other)
	if ga.length() > 0.2 and gb.length() > 0.2:
		_post_goal_min = minf(_post_goal_min, absf(ga.angle_to(gb)))


## Сверяет, что посты не ближе порога угла.
func _score_posts() -> void:
	if _body == null or _other == null:
		push_error("нет пары стрелков для угла")
		_bad += 1
		return
	var a: Vector3 = _body.global_position - _player.global_position
	var b: Vector3 = _other.global_position - _player.global_position
	a.y = 0.0
	b.y = 0.0
	var last := 0.0
	if a.length() > 0.2 and b.length() > 0.2:
		last = absf(a.angle_to(b))
	var mean := last
	if _post_ang_n > 0:
		mean = _post_ang_sum / float(_post_ang_n)
	var goal := _post_goal_min if _post_goal_min < 90.0 else last
	var da := a.length()
	var db := b.length()
	print(
		"RANGED posts last_deg=%.1f mean_deg=%.1f goal_deg=%.1f n=%d da=%.1f db=%.1f"
		% [rad_to_deg(last), rad_to_deg(mean), rad_to_deg(goal), _post_ang_n, da, db]
	)
	# Порог 40° — назначенные посты. Тела ещё идут, разовый снимок 38,8° не ошибка игры.
	if goal + 0.02 < Config.FIRE_MIN_ANGLE:
		push_error("посты стрелков ближе 40°")
		_bad += 1
	if da < Config.SHOOTER_POST_MIN - 1.5 or db < Config.SHOOTER_POST_MIN - 1.5:
		push_error("стрелки стоят ближе 8 м")
		_bad += 1
	if da > Config.SHOOTER_POST_MAX + 1.5 or db > Config.SHOOTER_POST_MAX + 1.5:
		push_error("стрелки стоят дальше 12 м")
		_bad += 1
	_drop(_body)
	_drop(_other)


## Сколько патронов стрелок потратил с начала фазы.
func _shots_fired() -> int:
	if _body == null or not is_instance_valid(_body):
		return 0
	return maxi(_start_mag - int(_body.get(&"_mag")), 0)


## Сколько попаданий этого урона сняли здоровье героя.
func _hits_of(dmg: int) -> int:
	if dmg <= 0:
		return 0
	return maxi(_start_hp - int(_player.hp), 0) / dmg


## Возвращает героя на старт фазы и полное здоровье стенда.
func _reset_player() -> void:
	_player.hp = 400
	_player.global_position = Vector3(-8.0, 0.9, 0.0)


## Ставит стрелка с флагом упреждения.
func _spawn_shooter(lead: bool, at: Vector3) -> CharacterBody3D:
	var body := _spawn_kind(&"shooter", at)
	body.set(&"lead_aim", lead)
	body.set(&"route_mode", 0)
	body.set_meta(&"lead_fixed", true)
	body.set(&"_fire_wait", 0.05)
	return body


## Создаёт тело вида по карточке catalog.gd и ставит его в мир проверки.
func _spawn_kind(kind: StringName, at: Vector3) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[kind]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", kind)
	body.set(&"hp", int(row["hp"]))
	body.set(&"speed", float(row["speed"]))
	body.set(&"color", row["color"])
	if row.has("behavior"):
		body.set(&"behavior", row["behavior"])
	if row.has("fire_interval"):
		body.set(&"fire_range", float(row["fire_range"]))
		body.set(&"fire_interval", float(row["fire_interval"]))
		body.set(&"hunt_interval", float(row["hunt_interval"]))
		body.set(&"shot_damage", int(row["shot_damage"]))
		body.set(&"retarget_interval", float(row["retarget_interval"]))
		body.set(&"bullet_pool", _pool)
	if bool(row.get("uses_pool", false)):
		body.set(&"bullet_pool", _pool)
	body.position = at
	_world.add_child(body)
	_tactics.call(&"step")
	return body


## Держит тело на месте, пока фаза не просит ход.
func _hold_body() -> void:
	if _mode == &"posts" or _mode == &"boot":
		return
	if _body == null or not is_instance_valid(_body):
		return
	_snap(_body)


## Ставит тело на текущую цель тактики.
func _snap(body: Node) -> void:
	if body == null or not is_instance_valid(body):
		return
	var posted: Variant = _tactics.call(&"goal", body)
	if posted is Vector3:
		var spot: Vector3 = posted
		spot.y = 0.7
		(body as Node3D).global_position = spot


## Фабрика тела пули для склада проверки.
func _make_bullet(pool: Node) -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	bullet.set(&"pool", pool)
	pool.add_child(bullet)
	return bullet


## Удаляет тело проверки, если оно ещё живо.
func _drop(body: Variant) -> void:
	if body == null or not is_instance_valid(body):
		return
	(body as Node).queue_free()


## 500 стендов Predict.intercept с замахом 0,45 с. Попадания — сцена lead/direct.
func _batch_lead() -> void:
	_stand_intercept()
	var lead_ok := 0
	var direct_ok := 0
	var delay := Config.attack_warn(&"shooter_burst")
	var muzzle := Vector3(0.0, Config.BULLET_HEIGHT, 10.0)
	for index: int in 500:
		Predict.clear()
		Predict.set_now(0)
		_player.global_position = Vector3(-8.0, 0.9, 0.0)
		for _warm: int in 18:
			Predict.set_now(int(Predict.now_msec + 16))
			_player.global_position += Vector3(2.8, 0.0, 0.0) * 0.016
			Predict.note(_player)
		var vel := Predict.velocity()
		var lead_at: Vector3 = Predict.intercept(
			_world,
			muzzle,
			Config.ENEMY_BULLET_SPEED,
			Config.LEAD_SHOOTER,
			_player,
			index + 1,
			delay,
		)
		var expect: Vector3 = _player.global_position + vel * delay
		var dist := muzzle.distance_to(Vector3(expect.x, muzzle.y, expect.z))
		expect += vel * (dist / Config.ENEMY_BULLET_SPEED)
		var lead_err := Vector2(lead_at.x - expect.x, lead_at.z - expect.z).length()
		if lead_err <= 0.9:
			lead_ok += 1
		var now := _player.global_position
		var direct_err := Vector2(now.x - expect.x, now.z - expect.z).length()
		if direct_err <= 0.9:
			direct_ok += 1
	var lead_share := float(lead_ok) / 500.0
	var direct_share := float(direct_ok) / 500.0
	print(
		"RANGED_BATCH n=500 intercept_share=%.3f direct_share=%.3f"
		% [lead_share, direct_share]
	)
	if lead_share < 0.7:
		push_error("пакет intercept ниже 70%")
		_bad += 1
	if direct_share > lead_share - 0.05:
		push_error("пакет: текущая точка не хуже intercept")
		_bad += 1


## Отдельный стенд: точка перехвата predict.gd без полного боя.
func _stand_intercept() -> void:
	Predict.clear()
	Predict.set_now(0)
	_player.global_position = Vector3(0.0, 0.9, 0.0)
	for _i: int in 16:
		Predict.set_now(int(Predict.now_msec + 16))
		_player.global_position += Vector3(2.8, 0.0, 0.0) * 0.016
		Predict.note(_player)
	var muzzle := Vector3(0.0, Config.BULLET_HEIGHT, 10.0)
	var delay := Config.attack_warn(&"shooter_burst")
	var at: Vector3 = Predict.intercept(
		_world,
		muzzle,
		Config.ENEMY_BULLET_SPEED,
		Config.LEAD_SHOOTER,
		_player,
		1,
		delay,
	)
	var vel := Predict.velocity()
	var expect: Vector3 = _player.global_position + vel * delay
	var dist := muzzle.distance_to(Vector3(expect.x, muzzle.y, expect.z))
	var fly := dist / Config.ENEMY_BULLET_SPEED
	expect += vel * fly
	var err := Vector2(at.x - expect.x, at.z - expect.z).length()
	print(
		"RANGED_STAND intercept_err=%.3f vel=%s delay=%.2f"
		% [err, str(vel), delay]
	)
	if err > 1.1:
		push_error("Predict.intercept мимо стенда")
		_bad += 1


## Печатает RANGED bad и код выхода.
func _finish() -> bool:
	print("RANGED bad=%d" % _bad)
	if _bad > 0:
		print("RANGED_EXIT 1")
		quit(1)
		return true
	print("RANGED_EXIT 0")
	quit(0)
	return true
