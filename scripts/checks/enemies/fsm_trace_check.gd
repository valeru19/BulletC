## Запись поведения шести видов: события, позиции, счётчики генераторов.
## Проверка, в игру не входит. Зерно, шаг 1/60 и путь героя фиксированы. Читает enemy_factory.gd, fsm_trace_player.gd.
## Док: docs/ENEMIES.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
## Подключает pool.gd.
const PoolScript := preload("res://scripts/combat/pool.gd")
## Подключает bullet.gd.
const BulletScript := preload("res://scripts/combat/bullet.gd")
## Подключает cover.gd.
const CoverScript := preload("res://scripts/world/cover/cover.gd")
## Подключает fsm_trace_player.gd.
const PlayerScript := preload("res://scripts/checks/enemies/fsm_trace_player.gd")
## Подключает predict.gd (упреждение хода игрока).
const Predict := preload("res://scripts/actors/enemies/core/predict.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
## Подключает enemy_factory.gd.
const Factory := preload("res://scripts/actors/enemies/core/enemy_factory.gd")
## Подключает night.gd.
const NightScript := preload("res://scripts/world/night/night.gd")
## Подключает ctx_stub.gd.
const CtxStub := preload("res://scripts/checks/runtime/ctx_stub.gd")
## Подключает rng_tap.gd (поток случайных чисел).
const RngTap := preload("res://scripts/runtime/rng_tap.gd")

## Служебное поле стенда проверки.
const GOLDEN_DIR := "res://scripts/checks/golden"
## Служебное поле стенда проверки.
const JOB_FRAMES := 1200
## Служебное поле стенда проверки.
const SNAP_EVERY := 60
## Постоянная проверки: код операции.
const SEED := 42
## Служебное поле стенда проверки.
const POS_EPS := 0.001
## Служебное поле стенда проверки.
const KINDS: Array[StringName] = [
	&"charger",
	&"sniper",
	&"grenadier",
	&"shooter",
	&"runner",
	&"swarm",
]
## Служебное поле стенда проверки.
const SCENES: Array[StringName] = [
	&"open",
	&"cover",
	&"reload",
	&"hit_wind",
	&"die_wind",
	&"los",
	&"mag",
]

## Собранный мир.
var _world: Node3D
## Тактика стенда.
var _tactics: Node
## Герой стенда.
var _player: CharacterBody3D
## Склад пуль стенда.
var _pool: Node
## Ствол стенда.
var _weapon: Node
## Тело.
var _body: CharacterBody3D
## Укрытие стенда.
var _cover: Node3D
## Служебное поле стенда проверки.
var _wall: StaticBody3D
## Ночной режим стенда.
var _night: Node
## Задания эталона.
var _jobs: Array = []
## Текущее задание эталона.
var _job: Dictionary = { }
## Текущее задание эталона номер шага.
var _job_i := -1
## Номер кадра.
var _frame := 0
## События.
var _events: Array = []
## Снимки.
var _snaps: Array = []
## Служебное поле стенда проверки.
var _runs: Array = []
## Прошлый.
var _prev: Dictionary = { }
## Прогон закончен.
var _hit_done := false
## Стенд готов.
var _ready_go := false
## Шаг прогона.
var _phase := 0
## Число ошибок.
var _bad := 0
## Служебное поле стенда проверки.
var _write := false
## Служебное поле стенда проверки.
var _self := false
## Служебное поле стенда проверки.
var _pass := 0
## Эталон.
var _gold_runs: Array = []
## Путь стенда.
var _dump_path := ""
## Путь стенда.
var _compare_path := ""
## Вид.
var _filter_kind := ""
## Собранная сцена.
var _filter_scene := ""
## Ночной режим стенда.
var _filter_night := -1
## Служебное поле стенда проверки.
var _first_diff := ""


## Собирает стенд, крутит задания, сверяет эталон и выходит.
func _process(_delta: float) -> bool:
	if _phase == 0:
		_boot()
		_phase = 1
		_next_job()
		return false
	if _phase == 1:
		var steps := 0
		while _ready_go and _frame < JOB_FRAMES and steps < JOB_FRAMES:
			_sim_frame()
			steps += 1
		return false
	return _finish()


## Читает ключи запуска, ставит зерно и список заданий.
func _boot() -> void:
	_parse_args(OS.get_cmdline_user_args())
	Engine.time_scale = 1.0
	seed(SEED)
	CtxStub.make()
	_world = Node3D.new()
	_world.name = "FsmTrace"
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
	_tactics.set_process(false)
	_tactics.call(&"bind", { "radius": 20 })
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	_world.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	_player.hp = 800
	_player.collision_layer = 0
	_player.collision_mask = 0
	_player.global_position = Vector3(0.0, 0.9, 0.0)
	_tactics.call(&"set_player", _player)
	var pool := Node.new()
	pool.set_script(PoolScript)
	_world.add_child(pool)
	pool.call(&"setup", Config.BULLET_POOL_LIMIT, _make_bullet.bind(pool))
	_pool = pool
	_weapon = Node.new()
	_weapon.name = "TraceWeapon"
	_weapon.set_script(preload("res://scripts/checks/enemies/fsm_trace_weapon.gd"))
	_weapon.add_to_group(&"weapon")
	_weapon.set(&"reload_danger", 0.0)
	_world.add_child(_weapon)
	for kind: StringName in KINDS:
		if _filter_kind != "" and String(kind) != _filter_kind:
			continue
		var nights: Array = [false]
		if kind == &"shooter" or kind == &"sniper":
			nights.append(true)
		for scene: StringName in SCENES:
			if _filter_scene != "" and String(scene) != _filter_scene:
				continue
			if scene == &"mag" and kind != &"shooter" and kind != &"sniper":
				continue
			for night: Variant in nights:
				if _filter_night == 1 and not bool(night):
					continue
				if _filter_night == 0 and bool(night):
					continue
				_jobs.append({ "kind": kind, "scene": scene, "night": bool(night) })


## Ключи --write и --self: запись эталона или сверка с собой.
func _parse_args(args: PackedStringArray) -> void:
	_write = args.has("--write")
	_self = args.has("--self") or not _gold_exists()
	for arg: String in args:
		if arg.begins_with("--dump="):
			_dump_path = arg.substr(7)
		elif arg.begins_with("--compare="):
			_compare_path = arg.substr(10)
		elif arg.begins_with("--kind="):
			_filter_kind = arg.substr(7)
		elif arg.begins_with("--scene="):
			_filter_scene = arg.substr(8)
		elif arg == "--night":
			_filter_night = 1
		elif arg == "--no-night":
			_filter_night = 0


## На диске есть файлы эталона всех шести видов.
func _gold_exists() -> bool:
	for kind: StringName in KINDS:
		if not FileAccess.file_exists(
			ProjectSettings.globalize_path("%s/enemies_%s.json" % [GOLDEN_DIR, kind])
		):
			return false
	return true


## Один кадр текущего задания: ход героя, тело, выборка.
func _sim_frame() -> void:
	if not _ready_go:
		return
	_frame += 1
	var t := float(_frame) / 60.0
	var dt := 1.0 / 60.0
	Predict.set_now(int(t * 1000.0))
	Steer.set_now(int(t * 1000.0))
	_player.global_position = _path(t)
	_player.velocity = _path_vel(t)
	Predict.note(_player)
	if _frame % 24 == 0:
		_tactics.call(&"step")
	_pulse_job(dt)
	_pulse_los()
	if _body != null and is_instance_valid(_body):
		_body.set_meta(&"trace_frame", _frame)
		_body.call(&"_physics_process", dt)
	_tick_grenades(dt)
	if _body != null and is_instance_valid(_body):
		_sample()
	if _frame >= JOB_FRAMES:
		_end_job()


## Закрывает задание и открывает следующее.
func _next_job() -> void:
	_job_i += 1
	if _job_i >= _jobs.size():
		if _self and _pass == 0:
			_gold_runs = _runs.duplicate(true)
			_runs = []
			_job_i = -1
			_pass = 1
			print("FSM_TRACE pass=2")
			_next_job()
			return
		_phase = 2
		return
	_job = _jobs[_job_i]
	_frame = 0
	_events = []
	_snaps = []
	_prev = { }
	_hit_done = false
	_ready_go = false
	seed(SEED)
	RngTap.reset()
	Predict.clear()
	Predict.set_now(0)
	Steer.reset_stand()
	if _pool != null:
		_pool.call(&"drain")
	_player.hp = 800
	_player.global_position = _path(0.0)
	_player.velocity = _path_vel(0.0)
	if _weapon != null:
		_weapon.set(&"reload_danger", 1.0 if _job["scene"] == &"reload" else 0.0)
	_tactics.call(&"bind", { "radius": 20 })
	_tactics.call(&"set_player", _player)
	_tactics.call(&"set_danger", 1.0 if _job["scene"] == &"reload" else 0.0)
	_clear_extras()
	_spawn_cover()
	_spawn_night()
	_spawn_body()
	_tactics.call(&"step")
	_ready_go = true
	_event("start")
	print(
		"FSM_TRACE job=%d/%d kind=%s scene=%s night=%s"
		% [_job_i + 1, _jobs.size(), _job["kind"], _job["scene"], _job["night"]]
	)


## Складывает запись задания в список прогона.
func _end_job() -> void:
	_ready_go = false
	_runs.append(
		{
			"kind": String(_job["kind"]),
			"scene": String(_job["scene"]),
			"night": bool(_job["night"]),
			"events": _events,
			"snaps": _snaps,
			"rng": {
				"global": RngTap.global_n,
				"map": 0,
				"arena": 0,
				"enemy": 0,
				"loot": 0,
				"event": 0,
				"cosmetic": 0,
				"seed": SEED,
			},
		}
	)
	_clear_extras()
	_next_job()


## Двигает гранаты мира стенда.
func _tick_grenades(dt: float) -> void:
	for node in _world.get_children():
		if not node.is_in_group(&"grenades"):
			continue
		node.set_physics_process(false)
		if node.has_method(&"_physics_process"):
			node.call(&"_physics_process", dt)


## Снимает тело, укрытие и ночь прошлого задания.
func _clear_extras() -> void:
	if _body != null and is_instance_valid(_body):
		_body.free()
	_body = null
	if _cover != null and is_instance_valid(_cover):
		_cover.free()
	_cover = null
	if _wall != null and is_instance_valid(_wall):
		_wall.free()
	_wall = null
	if _night != null and is_instance_valid(_night):
		_night.free()
	_night = null
	for node in _world.get_children():
		if node.is_in_group(&"grenades"):
			node.free()


## Ставит ящик, если сцена задания — укрытие.
func _spawn_cover() -> void:
	if _job["scene"] != &"cover":
		return
	_cover = StaticBody3D.new()
	_cover.set_script(CoverScript)
	_cover.position = Vector3(0.0, 0.0, 3.2)
	_world.add_child(_cover)


## Стена на 3–8 с: сначала линия есть, потом пропадает, потом снова есть.
func _pulse_los() -> void:
	if _job.get("scene", &"") != &"los":
		return
	if _frame == 480 and _wall != null and is_instance_valid(_wall):
		_wall.free()
		_wall = null
		return
	if _frame < 180 or _frame >= 480:
		return
	if _body == null or not is_instance_valid(_body):
		return
	var from: Vector3 = _body.global_position
	var to: Vector3 = _player.global_position
	from.y = 0.0
	to.y = 0.0
	var delta := to - from
	if delta.length_squared() < 0.04:
		return
	var n := delta.normalized()
	if _wall == null:
		_wall = StaticBody3D.new()
		_wall.collision_layer = Config.LAYER_WORLD
		_wall.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		if absf(n.x) >= absf(n.z):
			box.size = Vector3(0.5, 6.0, 18.0)
		else:
			box.size = Vector3(18.0, 6.0, 0.5)
		shape.shape = box
		shape.name = "LosBox"
		_wall.add_child(shape)
		_world.add_child(_wall)
	var shape_node := _wall.get_child(0) as CollisionShape3D
	if shape_node != null and shape_node.shape is BoxShape3D:
		var box := shape_node.shape as BoxShape3D
		if absf(n.x) >= absf(n.z):
			box.size = Vector3(0.5, 6.0, 18.0)
		else:
			box.size = Vector3(18.0, 6.0, 0.5)
	var at := from + n * minf(1.4, delta.length() * 0.5)
	_wall.position = Vector3(at.x, 0.0, at.z)


## Включает ночь, если задание ночное.
func _spawn_night() -> void:
	if not bool(_job["night"]):
		return
	_night = Node.new()
	_night.set_script(NightScript)
	_world.add_child(_night)
	_night.set(&"test_on", true)
	_night.set(&"room_lit", false)
	_night.set(&"lamp_on", true)
	_night.set(&"battery", Config.FLASHLIGHT_BATTERY)
	_night.set(&"_player", _player)


## Создаёт тело вида через enemy_factory.gd.
func _spawn_body() -> void:
	var kind: StringName = _job["kind"]
	var body: CharacterBody3D = Factory.create_body(kind)
	Factory.init_body(body, kind, { "affixes": [], "bullet_pool": _pool })
	body.set_meta(&"lead_fixed", true)
	body.set_meta(&"intercept_set", true)
	if "lead_aim" in body:
		body.set(&"lead_aim", true)
	if "route_mode" in body:
		body.set(&"route_mode", 0)
	if "intercept" in body:
		body.set(&"intercept", true)
	var nid := 1000 + _job_i * 16 + 3
	body.set_meta(&"trace_id", nid)
	body.set_meta(&"trace_frame", 0)
	_world.add_child(body)
	body.global_position = _spawn_at(kind)
	body.set_physics_process(false)
	body.collision_layer = 0
	body.collision_mask = 0
	_body = body
	if _job["scene"] == &"mag":
		if "_mag" in body:
			body.set(&"_mag", 1)
		if "_sniper_mag" in body:
			body.set(&"_sniper_mag", 1)
	if bool(_job["night"]) and kind == &"shooter":
		body.set(&"night_alert", false)
		body.set(
			&"patrol_points",
			[Vector3(-2.0, 0.7, 8.0), Vector3(2.0, 0.7, 8.5), Vector3(0.0, 0.7, 9.0)],
		)
		var rng := RandomNumberGenerator.new()
		rng.seed = SEED
		_night.call(&"arm_patrol", body, rng)


## Точка появления тела этого вида.
func _spawn_at(kind: StringName) -> Vector3:
	match kind:
		&"charger":
			return Vector3(6.1, 0.7, 2.0)
		&"sniper":
			return Vector3(0.0, 0.7, -16.0)
		&"grenadier":
			return Vector3(8.0, 0.7, 6.0)
		&"shooter":
			return Vector3(7.5, 0.7, 4.0)
		&"runner":
			return Vector3(2.4, 0.7, 2.2)
		_:
			return Vector3(1.8, 0.7, 1.6)


## Точка героя на заданной секунде траектории.
func _path(t: float) -> Vector3:
	return Vector3(sin(t * 0.55) * 4.5, 0.9, t * 0.55)


## Скорость героя на заданной секунде траектории.
func _path_vel(t: float) -> Vector3:
	return Vector3(cos(t * 0.55) * 4.5 * 0.55, 0.0, 0.55)


## Меняет условия сцены: укрытие, потеря взгляда, удар.
func _pulse_job(_delta: float) -> void:
	if _body == null or not is_instance_valid(_body):
		return
	var scene: StringName = _job["scene"]
	if scene != &"hit_wind" and scene != &"die_wind":
		return
	if _hit_done or not _in_wind():
		return
	_hit_done = true
	if scene == &"die_wind":
		_body.call(&"take_damage", 10000)
		_event("die_wind")
	else:
		_body.call(&"take_damage", 1)
		_event("hit_wind")


## Тело сейчас в замахе.
func _in_wind() -> bool:
	if _body == null or not is_instance_valid(_body):
		return false
	if "_wind" in _body and float(_body.get("_wind")) > 0.0:
		return true
	if "_line" in _body and float(_body.get("_line")) > 0.0:
		return true
	if "_telegraph" in _body and float(_body.get("_telegraph")) > 0.0:
		return true
	if "_dash" in _body and float(_body.get("_dash")) > 0.0:
		return true
	if "_bounce" in _body and float(_body.get("_bounce")) > 0.0:
		return true
	if "_lock_hold" in _body and bool(_body.get("_lock_hold")):
		return true
	return false


## Пишет снимок и события смены замаха, рывка, выстрела.
func _sample() -> void:
	var now := _pack()
	_emit_edge("wind", now)
	_emit_edge("dash", now)
	_emit_edge("rest", now)
	_emit_edge("bounce", now)
	_emit_edge("reload", now)
	_emit_edge("line", now)
	_emit_edge("fall", now)
	_emit_edge("peel", now)
	if int(now["hp"]) != int(_prev.get("hp", now["hp"])):
		if int(now["hp"]) <= 0:
			_event("die")
		else:
			_event("hurt")
	if int(now["mag"]) < int(_prev.get("mag", now["mag"])):
		_event("shot")
	if bool(now["lock"]) and not bool(_prev.get("lock", false)):
		_event("lock")
	if bool(now["laser"]) and not bool(_prev.get("laser", false)):
		_event("laser")
	if bool(now["see"]) and not bool(_prev.get("see", true)):
		_event("los_on")
	elif not bool(now["see"]) and bool(_prev.get("see", true)) and not _prev.is_empty():
		_event("los_off")
	if _frame % SNAP_EVERY == 0:
		_snaps.append({ "f": _frame, "p": now["p"], "v": now["v"], "hp": now["hp"] })
	_prev = now


## Снимок позы, скорости и флагов тела.
func _pack() -> Dictionary:
	var p: Vector3 = _body.global_position
	var v: Vector3 = _body.velocity
	return {
		"hp": int(_body.get("hp")),
		"p": [_r(p.x), _r(p.y), _r(p.z)],
		"v": [_r(v.x), _r(v.y), _r(v.z)],
		"wind": _flag("_wind"),
		"dash": _flag("_dash"),
		"rest": _flag("_rest"),
		"bounce": _flag("_bounce"),
		"reload": _flag("_sniper_reload") or _flag("_own_reload"),
		"see": Steer.sees(_body, _player.global_position),
		"line": _flag("_line"),
		"fall": bool(_body.get("_fall_ready")) if "_fall_ready" in _body else false,
		"peel": _flag("peel"),
		"lock": bool(_body.get("_lock_hold")) if "_lock_hold" in _body else false,
		"laser": _laser_on(),
		"mag": _mag(),
	}


## Остаток магазина тела, если поле есть.
func _mag() -> int:
	if "_sniper_mag" in _body:
		return int(_body.get("_sniper_mag"))
	if "_mag" in _body:
		return int(_body.get("_mag"))
	return 0


## Лазер снайпера сейчас виден на сцене.
func _laser_on() -> bool:
	var laser: Variant = _body.get("_laser")
	if laser == null:
		return false
	return bool((laser as Node).get("visible"))


## Числовое поле тела больше нуля.
func _flag(name: String) -> bool:
	if not name in _body:
		return false
	return float(_body.get(name)) > 0.0


## Пишет событие, когда флаг включился или выключился.
func _emit_edge(name: String, now: Dictionary) -> void:
	var on := bool(now[name])
	var was := bool(_prev.get(name, false))
	if on and not was:
		_event("%s_on" % name)
	elif was and not on:
		_event("%s_off" % name)


## Кладёт событие с кадром и точкой тела.
func _event(name: String) -> void:
	var p := [0.0, 0.0, 0.0]
	if _body != null and is_instance_valid(_body):
		var at: Vector3 = _body.global_position
		p = [_r(at.x), _r(at.y), _r(at.z)]
	_events.append({ "f": _frame, "e": name, "p": p, "rng": RngTap.global_n })


## Округляет число для эталона.
func _r(v: float) -> float:
	return snapped(v, 0.000001)


## Фабрика тела пули для склада проверки.
func _make_bullet(pool: Node) -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	bullet.set(&"pool", pool)
	pool.add_child(bullet)
	return bullet


## Пишет или сверяет эталон и выходит.
func _finish() -> bool:
	Engine.time_scale = 1.0
	if _self:
		_compare({ "jobs": _gold_runs }, { "jobs": _runs })
	elif _compare_path != "":
		var packed := _read_json(_compare_path)
		_compare(packed, { "jobs": _runs })
	elif _gold_exists() and _filter_kind == "":
		_compare(_load_gold(), { "jobs": _runs })
	if _dump_path != "":
		_write_json(_dump_path, { "jobs": _runs if not _self else _gold_runs })
	if _write and _bad == 0:
		_write_gold(_gold_runs if _self else _runs)
	print("FSM_TRACE bad=%d jobs=%d first=%s" % [_bad, _runs.size(), _first_diff])
	if _bad != 0:
		print("FSM_TRACE_EXIT 1")
		quit(1)
		return true
	print("FSM_TRACE_EXIT 0")
	quit(0)
	return true


## Читает эталон шести видов с диска.
func _load_gold() -> Dictionary:
	var jobs: Array = []
	for kind: StringName in KINDS:
		var packed := _read_json(
			ProjectSettings.globalize_path("%s/enemies_%s.json" % [GOLDEN_DIR, kind])
		)
		jobs.append_array(packed.get("jobs", []))
	return { "jobs": jobs }


## Пишет эталон шести видов на диск.
func _write_gold(runs: Array) -> void:
	var dir := ProjectSettings.globalize_path(GOLDEN_DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	for kind: StringName in KINDS:
		var slice: Array = []
		for row: Variant in runs:
			if String((row as Dictionary).get("kind")) == String(kind):
				slice.append(row)
		if slice.is_empty():
			continue
		var path := "%s/enemies_%s.json" % [dir, kind]
		_write_json(path, { "jobs": slice })
		print("FSM_TRACE wrote=%s jobs=%d" % [path, slice.size()])


## Пишет словарь в файл записи.
func _write_json(path: String, pack: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("не записать %s" % path)
		_bad += 1
		return
	file.store_string(JSON.stringify(pack, "\t"))
	file.close()
	print("FSM_TRACE dump=%s jobs=%d" % [path, (pack.get("jobs", []) as Array).size()])


## Читает словарь из файла записи.
func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("нет файла %s" % path)
		_bad += 1
		return { }
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("не открыть %s" % path)
		_bad += 1
		return { }
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("json %s" % path)
		_bad += 1
		return { }
	return parsed


## Сверяет список заданий эталона и прогона.
func _compare(gold: Dictionary, got: Dictionary) -> void:
	var a: Array = gold.get("jobs", [])
	var b: Array = got.get("jobs", [])
	if a.size() != b.size():
		_note("jobs %d vs %d" % [a.size(), b.size()])
		_bad += 1
		return
	for i: int in a.size():
		var ga: Dictionary = a[i]
		var gb: Dictionary = b[i]
		var tag := "job %d %s/%s night=%s" % [i, ga.get("kind"), ga.get("scene"), ga.get("night")]
		if (
			String(ga.get("kind")) != String(gb.get("kind"))
			or String(ga.get("scene")) != String(gb.get("scene"))
		):
			_note("%s метка" % tag)
			_bad += 1
			continue
		if not _same_events(ga.get("events", []), gb.get("events", []), tag):
			_bad += 1
		if not _same_rng(ga.get("rng", { }), gb.get("rng", { }), tag):
			_bad += 1
		if not _same_snaps(ga.get("snaps", []), gb.get("snaps", []), tag):
			_bad += 1


## Сверяет списки событий задания.
func _same_events(a: Variant, b: Variant, tag: String) -> bool:
	if typeof(a) != TYPE_ARRAY or typeof(b) != TYPE_ARRAY:
		_note("%s события тип" % tag)
		return false
	var aa: Array = a
	var bb: Array = b
	var n := mini(aa.size(), bb.size())
	for i: int in n:
		var ea: Dictionary = aa[i]
		var eb: Dictionary = bb[i]
		if String(ea.get("e", "")) != String(eb.get("e", "")):
			_note(
				"%s кадр=%s/%s событие %s vs %s rng=%s/%s p=%s/%s"
				% [
					tag,
					ea.get("f"),
					eb.get("f"),
					ea.get("e"),
					eb.get("e"),
					ea.get("rng"),
					eb.get("rng"),
					ea.get("p"),
					eb.get("p"),
				]
			)
			return false
		if int(ea.get("f", -1)) != int(eb.get("f", -2)):
			_note(
				"%s событие %s кадр %s vs %s rng=%s/%s p=%s/%s"
				% [
					tag,
					ea.get("e"),
					ea.get("f"),
					eb.get("f"),
					ea.get("rng"),
					eb.get("rng"),
					ea.get("p"),
					eb.get("p"),
				]
			)
			return false
		if int(ea.get("rng", -1)) != int(eb.get("rng", -1)):
			_note(
				"%s событие %s кадр %s rng %s vs %s"
				% [tag, ea.get("e"), ea.get("f"), ea.get("rng"), eb.get("rng")]
			)
			return false
		if not _vec_ok(ea.get("p", []), eb.get("p", []), POS_EPS):
			_note(
				"%s событие %s кадр %s позиция %s vs %s"
				% [tag, ea.get("e"), ea.get("f"), ea.get("p"), eb.get("p")]
			)
			return false
	if aa.size() != bb.size():
		_note("%s события длина %d vs %d" % [tag, aa.size(), bb.size()])
		return false
	return true


## Сверяет счётчики генератора случайных чисел.
func _same_rng(a: Variant, b: Variant, tag: String) -> bool:
	if typeof(a) != TYPE_DICTIONARY or typeof(b) != TYPE_DICTIONARY:
		_note("%s rng тип" % tag)
		return false
	var da: Dictionary = a
	var db: Dictionary = b
	for key: String in ["global", "map", "arena", "enemy", "loot", "event", "cosmetic", "seed"]:
		if int(da.get(key, -1)) != int(db.get(key, -2)):
			_note("%s rng %s %s vs %s" % [tag, key, da.get(key), db.get(key)])
			return false
	return true


## Сверяет снимки позиций.
func _same_snaps(a: Variant, b: Variant, tag: String) -> bool:
	if typeof(a) != TYPE_ARRAY or typeof(b) != TYPE_ARRAY:
		_note("%s позиции тип" % tag)
		return false
	var aa: Array = a
	var bb: Array = b
	if aa.size() != bb.size():
		_note("%s снимки длина %d vs %d" % [tag, aa.size(), bb.size()])
		return false
	for i: int in aa.size():
		var sa: Dictionary = aa[i]
		var sb: Dictionary = bb[i]
		if int(sa.get("f", -1)) != int(sb.get("f", -2)):
			_note("%s снимок кадр %s vs %s" % [tag, sa.get("f"), sb.get("f")])
			return false
		if int(sa.get("hp", 0)) != int(sb.get("hp", 1)):
			_note("%s снимок hp кадр %s" % [tag, sa.get("f")])
			return false
		if not _vec_ok(sa.get("p", []), sb.get("p", []), POS_EPS):
			_note(
				"%s снимок позиция кадр %s %s vs %s" % [tag, sa.get("f"), sa.get("p"), sb.get("p")]
			)
			return false
		if not _vec_ok(sa.get("v", []), sb.get("v", []), POS_EPS):
			_note(
				"%s снимок скорость кадр %s %s vs %s" % [tag, sa.get("f"), sa.get("v"), sb.get("v")]
			)
			return false
	return true


## Две точки совпадают в пределах допуска.
func _vec_ok(a: Variant, b: Variant, eps: float) -> bool:
	if typeof(a) != TYPE_ARRAY or typeof(b) != TYPE_ARRAY:
		return false
	var aa: Array = a
	var bb: Array = b
	if aa.size() != bb.size():
		return false
	for i: int in aa.size():
		if absf(float(aa[i]) - float(bb[i])) > eps:
			return false
	return true


## Запоминает первое расхождение и пишет ошибку.
func _note(text: String) -> void:
	if _first_diff == "":
		_first_diff = text
	push_error(text)
	print("FSM_TRACE_DIFF %s" % text)
