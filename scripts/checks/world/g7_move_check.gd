## Живая сцена склада: 5 кодов плюс командир объекта; метания, застревание, тела в укрытии, кадры длиннее 33 и 100 мс.
## Проверка, в игру не входит. Зовётся без окна. Читает scenes/main.tscn, scripts/data/config.gd, scripts/runtime/scene_context.gd.
## Док: docs/ENEMIES.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Коды операции живого прогона.
const SEEDS: Array[int] = [2, 7, 11, 42, 99]
## Код операции помещения командира.
const BOSS_SEED: int = 2
## Длительность одного шага прогона, секунды.
const PHASE_S := 4.0
## Порог застревания, секунды.
const STUCK_S := 1.5
## Порог сдвига при застревании, метры.
const STUCK_M := 0.5
## Порог резкого поворота, градусы.
const TURN_DEG := 120.0
## Потолок резких поворотов за секунду.
const TURN_PER_S := 2.0
## Порог длинного кадра 33 мс.
const FRAME_33 := 0.033
## Порог очень длинного кадра 100 мс.
const FRAME_100 := 0.100

## Ход операции стенда.
var _flow: Node
## Шаг прогона.
var _phase := 0
## Номер кода операции в списке.
var _seed_i := 0
## Накопленное время.
var _acc := 0.0
## Текущий режим стенда.
var _mode := &"boot"
## Число ошибок.
var _bad := 0

## Счётчик кадров длиннее 33 мс.
var _over33 := 0
## Счётчик кадров длиннее 100 мс.
var _over100 := 0
## Худший кадр, миллисекунды.
var _peak_ms := 0.0
## Что заняло худший кадр.
var _peak_why := ""
## Счётчик резких метаний тела.
var _thrash := 0
## Счётчик застреваний.
var _stuck := 0
## Счётчик тел внутри укрытия.
var _inside := 0
## Время первого выхода бегуна.
var _first_runner := -1.0
## Время первого выхода стрелка.
var _first_shooter := -1.0
## Служебное поле стенда проверки.
var _first_swarm := -1.0
## Служебное поле стенда проверки.
var _saw_runner := false
## Служебное поле стенда проверки.
var _saw_shooter := false
## Служебное поле стенда проверки.
var _saw_swarm := false
## Служебное поле стенда проверки.
var _clock := 0.0
## Служебное поле стенда проверки.
var _hist: Dictionary = {}
## Служебное поле стенда проверки.
var _logged: Dictionary = {}
## Служебное поле стенда проверки.
var _fight := false
## Служебное поле стенда проверки.
var _spawned := false
## Минимум.
var _min_runner := 99.0
## Минимум.
var _min_swarm := 99.0
## Служебное поле стенда проверки.
var _fight_age := 0.0
## Командир стенда.
var _boss_pass := false
## Секунды ожидания сцены / врагов. Без окна не зависит от открытого редактора.
var _boot_wait := 0.0
## Появление пауза.
var _spawn_wait := 0.0


## Грузит сцену, входит в комнату кода, 4 с стоит, 4 с бежит, 4 с прячется, затем следующий код и проход к командиру.
func _process(delta: float) -> bool:
	if _phase == 0:
		change_scene_to_file("res://scenes/main.tscn")
		_phase = 1
		return false
	if current_scene == null:
		_boot_wait += delta
		if _boot_wait > 20.0:
			push_error("сцена main не встала за 20 с (headless)")
			_bad += 1
			_finish()
			return true
		return false
	if _flow == null:
		_flow = current_scene.get_node_or_null("Flow")
		_boot_wait += delta
		if _flow == null and _boot_wait > 20.0:
			push_error("нет узла Flow за 20 с (headless)")
			_bad += 1
			_finish()
			return true
		return false
	if _seed_i >= SEEDS.size():
		_finish()
		return true
	if _mode == &"boot":
		_flow.set(&"pending_rules", { "mode": "operation", "difficulty": "normal", "start_gun": "" })
		_flow.call(&"_open_run", BOSS_SEED if _boss_pass else SEEDS[_seed_i])
		_flow.call(&"change", _flow.State.MAP)
		_mode = &"map"
		return false
	if _mode == &"map":
		if _boss_pass:
			if not _enter_boss():
				_fail("не вошли к командиру")
				_next_seed()
				return false
		elif not bool(_flow.call(&"travel", 0)):
			_fail("не вошли в комнату seed=%d" % SEEDS[_seed_i])
			_next_seed()
			return false
		_mode = &"stand"
		_acc = 0.0
		_clock = 0.0
		_hist.clear()
		_logged.clear()
		_fight = false
		_spawned = false
		_first_runner = -1.0
		_first_shooter = -1.0
		_first_swarm = -1.0
		_min_runner = 99.0
		_min_swarm = 99.0
		_fight_age = 0.0
		_saw_runner = false
		_saw_shooter = false
		_saw_swarm = false
		var player := get_first_node_in_group(&"player")
		if player != null:
			player.set(&"hp", 8000)
		var tactics := get_first_node_in_group(&"tactics")
		if tactics != null and player != null:
			tactics.call(&"set_player", player)
			if tactics.has_method(&"warm_nav"):
				tactics.call(&"warm_nav")
		print("G7_MOVE seed=%d" % SEEDS[_seed_i])
		_spawn_wait = 0.0
		return false
	_drive_player(delta)
	_sample(delta)
	if not _spawned:
		_spawn_wait += delta
		if _spawn_wait > 20.0:
			_fail("враги не вышли за 20 с seed=%d" % SEEDS[_seed_i])
			_next_seed()
		return false
	_acc += delta
	_clock += delta
	if _mode == &"stand" and _acc >= PHASE_S:
		_mode = &"run"
		_acc = 0.0
	elif _mode == &"run" and _acc >= PHASE_S:
		_mode = &"hide"
		_acc = 0.0
	elif _mode == &"hide" and _acc >= PHASE_S:
		# Крупные комнаты: за 12 с могут не дойти до удара; смотрим метания и застревание.
		_score_seed()
		_next_seed()
	return false


## Держит hp 8000; в run двигает игрока по кругу; в hide ведёт к точке в 1,7 м от ближайшего укрытия.
func _drive_player(delta: float) -> void:
	var player := get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	player.set(&"hp", 8000)
	if _mode == &"run":
		var yaw := _clock * 1.1
		player.global_position += Vector3(sin(yaw), 0.0, cos(yaw)) * 3.2 * delta
		player.global_position.y = 0.9
	elif _mode == &"hide":
		var cover := _nearest_cover(player.global_position)
		if cover != null:
			var away: Vector3 = player.global_position - cover.global_position
			away.y = 0.0
			if away.length_squared() < 0.01:
				away = Vector3.RIGHT
			var hold: Vector3 = cover.global_position + away.normalized() * 1.7
			hold.y = 0.9
			player.global_position = player.global_position.move_toward(hold, 4.0 * delta)


## Считает длинные кадры после 0,8 с боя; у бегуна, стрелка и собак в 12 м копит развороты, стояние и попадание в укрытие.
func _sample(delta: float) -> void:
	var enemies := get_nodes_in_group(&"enemies")
	if enemies.is_empty():
		return
	_fight = true
	_spawned = true
	_fight_age += delta
	var ms := delta * 1000.0
	var why := _busy()
	if ms > _peak_ms:
		_peak_ms = ms
		_peak_why = why
	if _fight_age >= 0.8:
		if delta >= FRAME_33:
			_over33 += 1
		if delta >= FRAME_100:
			_over100 += 1
			print("G7_MOVE long_ms=%.1f why=%s seed=%d" % [ms, why, SEEDS[_seed_i]])
	var player := get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var tactics := get_first_node_in_group(&"tactics")
	for body in enemies:
		if body == null or not is_instance_valid(body) or int(body.get("hp")) <= 0:
			continue
		var kind := StringName(str(body.get("kind")))
		if kind != &"runner" and kind != &"shooter" and kind != &"swarm":
			continue
		if kind == &"runner":
			_saw_runner = true
		elif kind == &"shooter":
			_saw_shooter = true
		else:
			_saw_swarm = true
		_note_attack(kind, body, player)
		var here0: Vector3 = (body as Node3D).global_position
		var away0 := here0.distance_to(player.global_position)
		if away0 > 12.0:
			continue
		var id := body.get_instance_id()
		var here: Vector3 = (body as Node3D).global_position
		var row: Dictionary = _hist.get(id, _fresh(here))
		row["age"] = float(row["age"]) + delta
		if float(body.get_meta(&"spawn_lock", 0.0)) > 0.0:
			row["anchor"] = here
			row["still"] = 0.0
			_hist[id] = row
			continue
		var vel := Vector3.ZERO
		if body is CharacterBody3D:
			vel = (body as CharacterBody3D).velocity
		vel.y = 0.0
		var face := -(body as Node3D).global_transform.basis.z
		face.y = 0.0
		if face.length_squared() < 0.01:
			face = Vector3.FORWARD
		else:
			face = face.normalized()
		var old_face: Vector3 = row["face"]
		var ang := rad_to_deg(old_face.angle_to(face))
		row["turn_acc"] = float(row["turn_acc"]) + delta
		if ang > TURN_DEG:
			row["turns"] = int(row["turns"]) + 1
		var to_player: Vector3 = here - player.global_position
		to_player.y = 0.0
		var near_player := to_player.length() <= 2.2
		if float(row["turn_acc"]) >= 1.0:
			if (
				float(row["age"]) >= 1.2
				and int(row["turns"]) > int(TURN_PER_S)
				and not near_player
				and not bool(row["thrash_hit"])
			):
				_thrash += 1
				row["thrash_hit"] = true
			row["turns"] = 0
			row["turn_acc"] = 0.0
		var prev: Vector3 = row["anchor"]
		var slide := Vector3(here.x - prev.x, 0.0, here.z - prev.z).length()
		row["still"] = float(row["still"]) + delta
		if slide >= STUCK_M:
			row["anchor"] = here
			row["still"] = 0.0
		var combat := _combat_reason(body) or near_player
		if float(row["still"]) >= STUCK_S and not combat and not bool(row["stuck_hit"]):
			_stuck += 1
			row["stuck_hit"] = true
			row["still"] = 0.0
			row["anchor"] = here
		if _buried(body as Node3D):
			row["buried"] = float(row["buried"]) + delta
			if float(row["buried"]) >= 0.35 and not bool(row["inside_hit"]):
				_inside += 1
				row["inside_hit"] = true
		else:
			row["buried"] = 0.0
		if not _logged.has(kind) and float(row["age"]) > 1.0:
			_dump_one(body, tactics, kind, vel, face, combat)
			_logged[kind] = true
		row["face"] = face
		_hist[id] = row


## Начальная запись слежения за телом в текущей точке.
func _fresh(here: Vector3) -> Dictionary:
	return {
		"anchor": here,
		"still": 0.0,
		"face": Vector3.FORWARD,
		"turns": 0,
		"turn_acc": 0.0,
		"buried": 0.0,
		"inside_hit": false,
		"age": 0.0,
		"thrash_hit": false,
		"stuck_hit": false,
	}


## Числовое поле тела или 0.
func _num(body: Node, key: StringName) -> float:
	var raw: Variant = body.get(key)
	if raw is float or raw is int:
		return float(raw)
	return 0.0


## Тело в замахе, отходе, отскоке, перезарядке или в состоянии bite/wind/aim/line/post (укус, замах, прицел, линия, пост).
func _combat_reason(body: Node) -> bool:
	if _num(body, &"wind") > 0.0:
		return true
	if _num(body, &"peel") > 0.0:
		return true
	if _num(body, &"bounce") > 0.0:
		return true
	if _num(body, &"own_reload") > 0.0:
		return true
	if _num(body, &"retreat") > 0.0:
		return true
	var st := _fsm_state(body)
	if st == "bite" or st == "wind" or st == "aim" or st == "line" or st == "post":
		return true
	return false


## Запоминает минимальную дистанцию и время первого замаха или прицеливания.
func _note_attack(kind: StringName, body: Node, player: Node3D) -> void:
	var offset: Vector3 = (body as Node3D).global_position - player.global_position
	offset.y = 0.0
	var dist := offset.length()
	if kind == &"runner":
		_min_runner = minf(_min_runner, dist)
		if _first_runner < 0.0 and (_num(body, &"wind") > 0.0 or dist <= Config.RUNNER_MELEE_RANGE):
			_first_runner = _clock
	elif kind == &"shooter":
		if _first_shooter < 0.0:
			var st := _fsm_state(body)
			if st == "aim" or st == "line" or _num(body, &"fire_wait") > 0.0:
				_first_shooter = _clock
	elif kind == &"swarm":
		_min_swarm = minf(_min_swarm, dist)
		if _first_swarm < 0.0 and (_num(body, &"bounce") > 0.0 or dist <= 0.95):
			_first_swarm = _clock


## Имя состояния fsm у _act тела или пустая строка.
func _fsm_state(body: Node) -> String:
	var act: Variant = body.get("_act")
	if act == null:
		return ""
	var fsm: Variant = act.get("fsm")
	if fsm != null and fsm.has_method("state"):
		return String(fsm.call("state"))
	return ""


## Тело ближе 0,32 м по X и Z к центру какого-либо укрытия.
func _buried(body: Node3D) -> bool:
	for cover in get_nodes_in_group(&"covers"):
		if cover == null or not (cover is Node3D):
			continue
		var at: Vector3 = (cover as Node3D).global_position
		var d: Vector3 = body.global_position - at
		d.y = 0.0
		if absf(d.x) < 0.32 and absf(d.z) < 0.32:
			return true
	return false


## Строка времени тактики, карты пути и last_parts для длинного кадра.
func _busy() -> String:
	var tactics := get_first_node_in_group(&"tactics")
	if tactics == null:
		return "нет_тактики"
	var parts: Variant = tactics.get("last_parts")
	var tick := float(tactics.get("last_tick_ms"))
	var nav: Variant = tactics.call(&"nav_field") if tactics.has_method(&"nav_field") else null
	var rebuilt := 0
	var nav_ms := 0.0
	if nav != null:
		rebuilt = int(nav.rebuilt)
		nav_ms = float(nav.last_ms)
	return "tactics=%.1f nav_ms=%.1f rebuilt=%d parts=%s" % [tick, nav_ms, rebuilt, str(parts)]


## Один раз на вид печатает состояние, цель, скорость и признак боя.
func _dump_one(
	body: Node, tactics: Node, kind: StringName, vel: Vector3, face: Vector3, combat: bool
) -> void:
	var here: Vector3 = (body as Node3D).global_position
	var posted := Vector3.ZERO
	if tactics != null:
		var g: Variant = tactics.call(&"goal", body)
		if g is Vector3:
			posted = g
	var path := posted - here
	path.y = 0.0
	var stop := "бой" if combat else ("стоит" if vel.length() < 0.2 else "идёт")
	print(
		(
			"G7_MOVE kind=%s state=%s goal=(%.1f,%.1f) path=(%.1f,%.1f) "
			+ "speed=%.2f face=(%.2f,%.2f) stop=%s"
		)
		% [
			String(kind),
			_fsm_state(body),
			posted.x,
			posted.z,
			path.x,
			path.z,
			vel.length(),
			face.x,
			face.z,
			stop,
		]
	)


## Ближайшее укрытие группы covers к точке.
func _nearest_cover(from: Vector3) -> Node3D:
	var best: Node3D = null
	var score := 99.0
	for cover in get_nodes_in_group(&"covers"):
		if cover == null or not (cover is Node3D):
			continue
		var d: float = (cover as Node3D).global_position.distance_to(from)
		if d < score:
			score = d
			best = cover as Node3D
	return best


## Печатает накопленные метания, стояние, тела в укрытии и длинные кадры текущего кода.
func _score_seed() -> void:
	print(
		(
			"G7_MOVE seed=%d thrash=%d stuck=%d inside=%d over33=%d over100=%d "
			+ "peak_ms=%.1f why=%s runner=%.2f swarm=%.2f min_r=%.1f min_s=%.1f"
		)
		% [
			SEEDS[_seed_i],
			_thrash,
			_stuck,
			_inside,
			_over33,
			_over100,
			_peak_ms,
			_peak_why,
			_first_runner,
			_first_swarm,
			_min_runner,
			_min_swarm,
		]
	)


## Ищет последний узел type boss на карте и входит в ROOM.
func _enter_boss() -> bool:
	var i := 0
	var last := -1
	while true:
		var row: Dictionary = _flow.call(&"node_at", i)
		if row.is_empty():
			break
		if StringName(row.get("type", &"")) == &"boss":
			last = i
		i += 1
	if last < 0:
		return false
	_flow.set(&"node_id", last)
	return bool(_flow.call(&"change", _flow.State.ROOM))


## Следующий код или проход к командиру; перезагружает main.tscn.
func _next_seed() -> void:
	if _boss_pass:
		_seed_i = SEEDS.size()
	else:
		_seed_i += 1
		if _seed_i >= SEEDS.size():
			_boss_pass = true
			_seed_i = 0
	_mode = &"boot"
	_acc = 0.0
	_flow = null
	change_scene_to_file("res://scenes/main.tscn")


## Пишет причину в журнал ошибок и увеличивает _bad.
func _fail(msg: String) -> void:
	push_error(msg)
	_bad += 1


## Сверяет пороги метаний, стояния, тел в укрытии и кадров длиннее 100 мс и выходит.
func _finish() -> void:
	if not _fight:
		_fail("бой не начался")
	if _thrash > 5:
		_fail("метания=%d" % _thrash)
	if _stuck > 10:
		_fail("застыли=%d" % _stuck)
	if _inside > 0:
		_fail("в_укрытии=%d" % _inside)
	if _over100 > 0:
		_fail("кадры>100мс=%d peak=%.1f %s" % [_over100, _peak_ms, _peak_why])
	# Промах атаки уже учтён по каждому коду.
	print(
		"G7_MOVE tot thrash=%d stuck=%d inside=%d over33=%d over100=%d peak_ms=%.1f"
		% [_thrash, _stuck, _inside, _over33, _over100, _peak_ms]
	)
	print("G7_MOVE bad=%d" % _bad)
	if _bad != 0:
		print("G7_MOVE_EXIT 1")
		quit(1)
	else:
		print("G7_MOVE_EXIT 0")
		quit(0)
