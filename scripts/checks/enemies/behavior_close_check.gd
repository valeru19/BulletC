## Ближний бой: перехват раньше прямого хода, слоты собак, укус, таран по курсу и с поворотом.
## Проверка, в игру не входит. Читает catalog.gd, steer.gd, predict.gd.
## Док: docs/ENEMIES.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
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
## Шаг прогона.
var _phase := 0
## Прошедшее время стенда.
var _elapsed := 0.0
## Служебное поле стенда проверки.
var _drive := Vector3(2.8, 0.0, 0.0)
## Текущий режим стенда.
var _mode := &"idle"
## Служебное поле стенда проверки.
var _runner: CharacterBody3D
## Служебное поле стенда проверки.
var _touch_a := -1.0
## Служебное поле стенда проверки.
var _touch_b := -1.0
## Служебное поле стенда проверки.
var _dogs: Array[Node] = []
## Служебное поле стенда проверки.
var _hist: Array[int] = []
## Сумма.
var _hist_sum: Array[int] = []
## Служебное поле стенда проверки.
var _dog_rounds := 0
## Служебное поле стенда проверки.
var _bite_dog: CharacterBody3D
## Служебное поле стенда проверки.
var _bites := 0
## Служебное поле стенда проверки.
var _lands := 0
## Служебное поле стенда проверки.
var _first_land := false
## Служебное поле стенда проверки.
var _charger: CharacterBody3D
## Служебное поле стенда проверки.
var _charge_hit := false
## Служебное поле стенда проверки.
var _saw_wind := false
## Поворот.
var _turn_hit := false
## Поворот.
var _turn_setup := false
## Служебное поле стенда проверки.
var _last_bite := -1.0


## Ведёт фазы: перехват, прямой ход, слоты собак, укус, таран по курсу и с поворотом.
func _process(delta: float) -> bool:
	if _phase == 0:
		_boot()
		_phase = 1
		_mode = &"intercept"
		_spawn_runner(true)
		return false
	_drive_player(delta)
	Predict.note(_player)
	match _mode:
		&"intercept":
			_elapsed += delta
			if _touched(_runner) and _touch_a < 0.0:
				_touch_a = _elapsed
				print("CLOSE intercept_s=%.2f" % _touch_a)
				_drop(_runner)
				_mode = &"direct"
				_elapsed = 0.0
				_player.global_position = Vector3(0.0, 0.9, 0.0)
				_spawn_runner(false)
			elif _elapsed > 8.0:
				push_error("перехватчик не коснулся за 8 с")
				_bad += 1
				_drop(_runner)
				_mode = &"direct"
				_elapsed = 0.0
				_player.global_position = Vector3(0.0, 0.9, 0.0)
				_spawn_runner(false)
		&"direct":
			_elapsed += delta
			if _touched(_runner) and _touch_b < 0.0:
				_touch_b = _elapsed
				print("CLOSE direct_s=%.2f" % _touch_b)
				_drop(_runner)
				_begin_dogs()
			elif _elapsed > 10.0:
				push_error("прямой не коснулся за 10 с")
				_bad += 1
				_drop(_runner)
				_begin_dogs()
		&"dogs":
			_elapsed += delta
			_sample_dogs()
			if _elapsed >= 8.0:
				_collect_dogs()
				_clear_dogs()
				_dog_rounds += 1
				if _dog_rounds < 3:
					_spawn_dog_ring()
				else:
					_score_dogs()
					_begin_bites()
		&"bites":
			_elapsed += delta
			_tick_bites()
			if _bites >= 31:
				_score_bites()
				_drop(_bite_dog)
				_begin_charger(false)
		&"charge_warm":
			_elapsed += delta
			if _elapsed >= 0.4:
				var origin := _player.global_position
				_charger = _spawn_kind(&"charger", origin + Vector3(3.5, -0.2, 5.2))
				_tactics.call(&"set_danger", 1.0)
				_tactics.call(&"step")
				_elapsed = 0.0
				_mode = &"charge_miss" if _turn_setup else &"charge_hit"
		&"charge_hit":
			_elapsed += delta
			if (
				_charger != null and is_instance_valid(_charger)
				and float(_charger.get(&"_wind")) > 0.0
			):
				_saw_wind = true
			if int(_player.hp) < 400:
				_charge_hit = true
			if _elapsed >= 4.0:
				print(
					"CLOSE charger_uniform hit=%s wind=%s hp=%d"
					% [str(_charge_hit), str(_saw_wind), int(_player.hp)]
				)
				if not _charge_hit:
					push_error("таран не попал при ровном ходе")
					_bad += 1
				_drop(_charger)
				_begin_charger(true)
		&"charge_miss":
			_elapsed += delta
			if float(_charger.get(&"_wind")) > 0.05:
				_saw_wind = true
				_drive = Vector3(-Config.PLAYER_SPEED, 0.0, 0.0)
			if int(_player.hp) < 400:
				_turn_hit = true
			if _elapsed >= 4.5:
				print(
					"CLOSE charger_turn hit=%s wind=%s hp=%d"
					% [str(_turn_hit), str(_saw_wind), int(_player.hp)]
				)
				if _turn_hit:
					push_error("таран попал после смены направления")
					_bad += 1
				_drop(_charger)
				_finish()
				return true
	return false


## Собирает мир, героя, склад пуль и тактику.
func _boot() -> void:
	_world = Node3D.new()
	_world.name = "Close"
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
	_player.global_position = Vector3(0.0, 0.9, 0.0)
	_tactics.call(&"set_player", _player)
	_hist.resize(6)
	_hist_sum.resize(6)
	for i: int in 6:
		_hist[i] = 0
		_hist_sum[i] = 0


## Двигает героя заданной скоростью по полу.
func _drive_player(delta: float) -> void:
	_player.velocity = _drive
	_player.global_position += Vector3(_drive.x, 0.0, _drive.z) * delta
	_player.global_position.y = 0.9


## Ставит боевика. Флаг cut включает перехват.
func _spawn_runner(cut: bool) -> void:
	var row: Dictionary = Catalog.enemies()[&"runner"]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", &"runner")
	body.set(&"hp", int(row["hp"]))
	body.set(&"speed", float(row["speed"]))
	body.set(&"hunt_speed", float(row["hunt_speed"]))
	body.set(&"color", row["color"])
	body.set(&"melee_damage", int(row["melee_damage"]))
	body.set(&"melee_range", float(row["melee_range"]))
	body.set(&"melee_cooldown", float(row["melee_cooldown"]))
	body.set_meta(&"intercept_set", true)
	body.set(&"intercept", cut)
	body.position = Vector3(10.0, 0.7, 8.0)
	_world.add_child(body)
	body.set(&"intercept", cut)
	_runner = body
	_tactics.call(&"step")


## Тело подошло к герою ближе порога касания.
func _touched(body: Node) -> bool:
	if body == null or not is_instance_valid(body):
		return false
	var here := (body as Node3D).global_position
	return here.distance_to(_player.global_position) <= Config.RUNNER_MELEE_RANGE


## Сверяет, что перехватчик коснулся героя раньше прямого хода хотя бы на 0,5 с, и ставит кольцо собак.
func _begin_dogs() -> void:
	if _touch_a >= 0.0 and _touch_b >= 0.0:
		var gap := _touch_b - _touch_a
		print("CLOSE intercept_lead_s=%.2f" % gap)
		if gap < 0.5:
			push_error("перехватчик не опередил прямого на 0.5 с")
			_bad += 1
	_mode = &"dogs"
	_dog_rounds = 0
	_player.global_position = Vector3(0.0, 0.9, 0.0)
	_drive = Vector3.ZERO
	_spawn_dog_ring()


## Ставит шесть собак кольцом вокруг героя.
func _spawn_dog_ring() -> void:
	_elapsed = 0.0
	for i: int in 6:
		_hist[i] = 0
	_player.global_position = Vector3(0.0, 0.9, 0.0)
	for index: int in 6:
		var yaw := TAU * float(index) / 6.0
		_dogs.append(_spawn_kind(&"swarm", Vector3(cos(yaw) * 4.0, 0.7, sin(yaw) * 4.0)))
	_tactics.call(&"step")


## Копит, в каком секторе стоит каждая собака.
func _sample_dogs() -> void:
	if _elapsed < 2.0:
		return
	for dog: Node in _dogs:
		if dog == null or not is_instance_valid(dog):
			continue
		if float(dog.get(&"_bounce")) > 0.0:
			continue
		var offset: Vector3 = (dog as Node3D).global_position - _player.global_position
		var yaw := atan2(offset.x, offset.z)
		if yaw < 0.0:
			yaw += TAU
		var bin := clampi(int(floor(yaw / (TAU / 6.0))), 0, 5)
		_hist[bin] += 1


## Печатает гистограмму секторов круга собак.
func _collect_dogs() -> void:
	print("CLOSE dog_hist round=%d bins=%s" % [_dog_rounds + 1, str(_hist)])
	for i: int in 6:
		_hist_sum[i] += _hist[i]


## Сверяет, что пик сектора не больше двух средних.
func _score_dogs() -> void:
	var rounds := maxi(1, _dog_rounds)
	var avg: Array[float] = []
	avg.resize(6)
	var sum := 0.0
	var peak := 0.0
	for i: int in 6:
		avg[i] = float(_hist_sum[i]) / float(rounds)
		sum += avg[i]
		peak = maxf(peak, avg[i])
	var mean := sum / 6.0
	print(
		"CLOSE dog_hist rounds=%d peak=%.1f mean=%.1f bins=%s"
		% [rounds, peak, mean, str(avg)]
	)
	if mean > 0.0 and peak > mean * 2.0:
		push_error("слоты собак с пиком больше 2× среднего")
		_bad += 1


## Удаляет собак текущего круга.
func _clear_dogs() -> void:
	for dog: Node in _dogs:
		_drop(dog)
	_dogs.clear()


## Ставит одну собаку для серии укусов.
func _begin_bites() -> void:
	_mode = &"bites"
	_elapsed = 0.0
	_player.hp = 400
	_player.global_position = Vector3(0.0, 0.9, 0.0)
	_drive = Vector3.ZERO
	_bite_dog = _spawn_kind(&"swarm", Vector3(0.4, 0.7, 0.2))
	_tactics.call(&"set_danger", 1.0)
	_tactics.call(&"step")


## Копит первый укус и долю следующих.
func _tick_bites() -> void:
	if _bite_dog == null or not is_instance_valid(_bite_dog):
		return
	if _elapsed < 0.2:
		return
	if _elapsed - _last_bite < 0.03:
		return
	_last_bite = _elapsed
	if _bites >= 31:
		return
	_player.hp = 400
	_bite_dog.call(&"_try_bite", _player, Vector3(0.3, 0.0, 0.0))
	_bites += 1
	if int(_player.hp) < 400:
		_lands += 1
		if _bites == 1:
			_first_land = true


## Сверяет, что первый укус прошёл и доля следующих не ниже 0,7.
func _score_bites() -> void:
	print(
		"CLOSE bites first=%s lands=%d of extra=%d"
		% [str(_first_land), _lands, maxi(_bites - 1, 0)]
	)
	if not _first_land:
		push_error("первый укус собаки не прошёл")
		_bad += 1
	var extra := _bites - 1
	if extra >= 8:
		var share := float(_lands - 1) / float(extra)
		print("CLOSE bite_share=%.2f" % share)
		if share < 0.7 or share > 1.0001:
			push_error("повторные укусы не похожи на шанс 0.9")
			_bad += 1


## Ставит таран. Флаг turn включает поворот героя.
func _begin_charger(turn: bool) -> void:
	_elapsed = 0.0
	_saw_wind = false
	_turn_setup = turn
	_player.hp = 400
	_player.global_position = Vector3(0.0, 0.9, 0.0)
	_drive = Vector3(Config.PLAYER_SPEED, 0.0, 0.0)
	if _charger != null:
		_drop(_charger)
		_charger = null
	_mode = &"charge_warm"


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
	if row.has("melee_damage"):
		body.set(&"melee_damage", int(row["melee_damage"]))
		body.set(&"melee_range", float(row["melee_range"]))
		body.set(&"melee_cooldown", float(row["melee_cooldown"]))
	body.position = at
	_world.add_child(body)
	return body


## Удаляет тело проверки, если оно ещё живо.
func _drop(body: Node) -> void:
	if body == null or not is_instance_valid(body):
		return
	body.queue_free()


## Печатает CLOSE bad и код выхода.
func _finish() -> void:
	print("CLOSE bad=%d" % _bad)
	if _bad > 0:
		print("CLOSE_EXIT 1")
		quit(1)
		return
	print("CLOSE_EXIT 0")
	quit(0)
