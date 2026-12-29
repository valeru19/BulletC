## Живой прогон осады: коды 2 и 7, две сложности, стоять и ходить, эвакуация и счёт без бонуса времени.
## Проверка, в игру не входит. Зовётся без окна. Читает scenes/main.tscn, scripts/data/config.gd.
## Док: docs/IMPLEMENTED.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")

## Ход операции стенда.
var _flow: Node
## Служебное поле стенда проверки.
var _frames := 0
## Накопленное время.
var _acc := 0.0
## Последний волна стенда.
var _last_wave := -1
## Пик живые.
var _peak_alive := 0
## Помещение стенда.
var _room_hops := 0
## Следующий.
var _next_hop := 8.0
## Число ошибок.
var _bad := 0
## Номер шага.
var _index := 0
## Служебное поле стенда проверки.
var _cases: Array = [
	{ "seed": 2, "diff": "normal", "walk": false },
	{ "seed": 2, "diff": "hard", "walk": true },
	{ "seed": 7, "diff": "normal", "walk": true },
	{ "seed": 7, "diff": "hard", "walk": false },
]
## Шаг прогона.
var _phase := 0
## Служебное поле стенда проверки.
var _case: Dictionary = { }
## Служебное поле стенда проверки.
var _dumped := false


## Грузит сцену, по очереди открывает четыре случайа осады на time_scale 40 и после конца случайа перезагружает сцену.
func _process(delta: float) -> bool:
	_frames += 1
	if _phase == 0:
		change_scene_to_file("res://scenes/main.tscn")
		_phase = 1
		return false
	if current_scene == null:
		return false
	if _flow == null:
		_flow = current_scene.get_node_or_null("Flow")
		return false
	if _index >= _cases.size():
		Engine.time_scale = 1.0
		print("SIEGE_FULL bad=%d" % _bad)
		if _bad != 0:
			quit(1)
			return true
		print("SIEGE_FULL_EXIT 0")
		quit(0)
		return true
	_case = _cases[_index]
	if _phase == 1:
		_flow.set(
			&"pending_rules",
			{ "mode": "siege", "difficulty": String(_case["diff"]), "start_gun": "" },
		)
		_flow.call(&"_open_run", int(_case["seed"]))
		_flow.call(&"change", _flow.State.MAP)
		_phase = 2
		return false
	if _phase == 2:
		_flow.call(&"travel", 0)
		Engine.time_scale = 40.0
		var player := get_first_node_in_group(&"player")
		if player != null:
			player.set(&"hp", 8000)
		print(
			"CASE seed=%d diff=%s walk=%s"
			% [int(_case["seed"]), String(_case["diff"]), str(_case["walk"])]
		)
		_phase = 3
		return false
	if _phase != 3:
		return false
	_acc += delta
	_tick_case()
	if int(_flow.get(&"state")) == int(_flow.State.RUN_END) or _acc > 900.0:
		_end_case()
		_index += 1
		_phase = 1
		Engine.time_scale = 1.0
		_acc = 0.0
		_frames = 20
		_last_wave = -1
		_peak_alive = 0
		_room_hops = 0
		_next_hop = 8.0
		_dumped = false
		_flow = null
		change_scene_to_file("res://scenes/main.tscn")
	return false


## Держит здоровье игрока, ускоряет следующую волну если врагов нет, убивает живых, при walk переносит игрока в соседнее помещение каждые 8 с.
func _tick_case() -> void:
	Engine.time_scale = 40.0
	var siege := get_first_node_in_group(&"siege")
	var player := get_first_node_in_group(&"player") as Node3D
	if player != null:
		player.set(&"hp", 8000)
	if siege != null:
		if (
			int(siege.get(&"wave")) >= 1 and float(siege.get(&"next_in")) > 0.4
			and int(siege.get(&"wave")) < int(siege.get(&"wave_max"))
		):
			if get_nodes_in_group(&"enemies").is_empty():
				siege.set(&"next_in", 0.05)
	if siege != null and not _dumped:
		_dump_geo(siege)
		_dumped = true
	var alive := get_nodes_in_group(&"enemies").size()
	if alive > _peak_alive:
		_peak_alive = alive
	if alive > Config.SIEGE_ALIVE_CAP:
		_fail("потолок 90 превышен")
	_kill()
	if siege != null:
		var wave := int(siege.get(&"wave"))
		if wave != _last_wave:
			_last_wave = wave
			var wait_n := 0
			var wait: Variant = siege.get(&"_wait")
			if wait is Array:
				wait_n = (wait as Array).size()
			print(
				"t=%.1f wave=%d alive=%d wait=%d crates=%d room=%d hops=%d"
				% [
					_acc,
					wave,
					alive,
					wait_n,
					get_nodes_in_group(&"siege_crates").size(),
					int(siege.get(&"room")),
					_room_hops,
				]
			)
	if bool(_case.get("walk", false)) and player != null and siege != null and _acc >= _next_hop:
		_next_hop += 8.0
		var next_room := (int(siege.get(&"room")) + 1) % 3
		player.global_position = siege.call(&"room_center", next_room)
		_room_hops += 1


## Снимает здоровье живым врагам через take_damage или _die, иначе queue_free.
func _kill() -> void:
	for node in get_nodes_in_group(&"enemies"):
		if int(node.get(&"hp")) <= 0:
			continue
		node.set(&"hp", 1)
		if node.has_method(&"take_damage"):
			node.call(&"take_damage", 50)
		if int(node.get(&"hp")) > 0 and node.has_method(&"_die"):
			node.call(&"_die")
		elif int(node.get(&"hp")) > 0:
			node.set(&"hp", 0)
			node.queue_free()


## Один раз печатает число стен и дверей комплекса и требует 8 дверей появления и не меньше 8 стен.
func _dump_geo(siege: Node) -> void:
	var walls := get_nodes_in_group(&"siege_shell").size()
	var doors := get_nodes_in_group(&"siege_doors").size()
	print(
		"GEO walls=%d doors=%d pass=%.1f r0=%s r1=%s r2=%s"
		% [
			walls,
			doors,
			Config.SIEGE_PASS,
			str(siege.call(&"room_at", Vector3(-16, 0, 0))),
			str(siege.call(&"room_at", Vector3(0, 0, 0))),
			str(siege.call(&"room_at", Vector3(16, 0, 0))),
		]
	)
	if doors != 8:
		_fail("дверей спавна не 8")
	if walls < 8:
		_fail("стен комплекса мало")


## После случайа требует победу, пик живых не выше потолка, счёт без бонуса времени и хотя бы один переход при walk.
func _end_case() -> void:
	Engine.time_scale = 1.0
	var won := bool(_flow.get(&"victory"))
	print(
		"END seed=%d victory=%s t=%.1f peak=%d hops=%d score=%d"
		% [
			int(_case["seed"]),
			str(won),
			_acc,
			_peak_alive,
			_room_hops,
			int(_flow.call(&"compute_score")) if _flow.has_method(&"compute_score") else 0,
		]
	)
	if not won:
		_fail("эвакуация не наступила")
	if _peak_alive > Config.SIEGE_ALIVE_CAP:
		_fail("пик живых выше 90")
	var siege := get_first_node_in_group(&"siege")
	var wave_n := int(siege.get(&"wave")) if siege != null else 0
	var kills := int(_flow.get(&"kills")) * Config.SCORE_KILL
	var want := kills + wave_n * Config.SCORE_WAVE + Config.SCORE_WIN
	if bool(_flow.get(&"start_solo")):
		want = int(round(float(want) * Config.START_REVOLVER_SCORE_MULT))
	var score := int(_flow.call(&"compute_score"))
	if score != want:
		_fail("счёт осады не без бонуса времени")
	if bool(_case.get("walk", false)) and _room_hops < 1:
		_fail("переходов между помещениями не было")


## Пишет причину в журнал ошибок и увеличивает счётчик нарушений.
func _fail(why: String) -> void:
	push_error(why)
	_bad += 1
