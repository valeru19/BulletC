## Предсказанная точка игрока: сглаженная скорость, ошибка прицела и луч до препятствия.
## Таран, стрелок, снайпер, гранатомётчик и командир зовут point или intercept. note пишет положение игрока. extends RefCounted.
## Док: docs/ENEMIES.md

extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")

## Окно положений игрока: время и точка.
static var _stamp: Array = []
## Последнее направление хода игрока.
static var _head: Vector3 = Vector3.FORWARD
## ≥ 0: часы проверки, чтобы пакет 500 прогонов не жил в одном кадре.
static var _now_msec: int = -1
## Для модулей и проверок: линтер считает `_now_msec` приватным.
static var now_msec: int:
	get:
		return _now_msec
	set(value):
		_now_msec = value


## Сбрасывает окно. Нужно проверкам между сценами и фазами.
static func clear() -> void:
	_stamp.clear()
	_head = Vector3.FORWARD
	_now_msec = -1


## Задаёт часы для стенда. −1 возвращает к Time.get_ticks_msec.
static func set_now(msec: int) -> void:
	_now_msec = msec


## Запоминает положение игрока. Окно PREDICT_WINDOW, не мгновенная скорость.
static func note(player: Node3D) -> void:
	if player == null or not is_instance_valid(player):
		return
	var now := _now_msec if _now_msec >= 0 else Time.get_ticks_msec()
	_stamp.append({ "t": now, "p": player.global_position })
	var cut := now - int(Config.PREDICT_WINDOW * 1000.0)
	while _stamp.size() > 1 and int(_stamp[0]["t"]) < cut:
		_stamp.pop_front()
	var vel := velocity()
	if vel.length() >= Config.STILL_SPEED:
		_head = vel.normalized()


## Сглаженная горизонтальная скорость за окно.
static func velocity() -> Vector3:
	if _stamp.size() < 2:
		return Vector3.ZERO
	var a: Dictionary = _stamp[0]
	var b: Dictionary = _stamp[_stamp.size() - 1]
	var dt := float(int(b["t"]) - int(a["t"])) / 1000.0
	if dt < 0.001:
		return Vector3.ZERO
	var delta: Vector3 = b["p"] - a["p"]
	delta.y = 0.0
	return delta / dt


## Направление хода. Если стоит — последнее известное.
static func heading() -> Vector3:
	if _head.length_squared() < 0.01:
		return Vector3.FORWARD
	return _head.normalized()


## Точка через t секунд с ошибкой LEAD_ERROR, обрезанная ареной и укрытием.
static func point(_space: Node, player: Node3D, t: float, seed_id: int = 0) -> Vector3:
	if player == null:
		return Vector3.ZERO
	var raw: Vector3 = player.global_position + velocity() * maxf(t, 0.0)
	raw.y = player.global_position.y
	raw += _error(seed_id)
	return clamp_ray(player, player.global_position, raw)


## Перехват снаряда: t, где путь пули равен пути цели, не больше max_t.
## Задержка delay — сколько ещё ждать до выстрела (замах линии), цель сдвигается на vel*delay.
static func intercept(
	_space: Node,
	muzzle: Vector3,
	speed: float,
	max_t: float,
	player: Node3D,
	seed_id: int = 0,
	delay: float = 0.0,
) -> Vector3:
	var cap := maxf(max_t, 0.05)
	if player == null:
		return Vector3.ZERO
	var vel := velocity()
	vel.y = 0.0
	var wait := maxf(delay, 0.0)
	if speed <= 0.2:
		return point(_space, player, cap + wait, seed_id)
	var origin: Vector3 = player.global_position + vel * wait
	origin.y = muzzle.y
	var w := origin - muzzle
	w.y = 0.0
	# Квадратное уравнение: путь пули равен пути цели за время t.
	var a := vel.dot(vel) - speed * speed
	var b := 2.0 * w.dot(vel)
	var c := w.dot(w)
	var t := cap
	if absf(a) < 0.0001:
		# Скорости почти равны: линейный случай, один корень.
		if absf(b) > 0.0001:
			t = clampf(-c / b, 0.0, cap)
	else:
		var disc := b * b - 4.0 * a * c
		if disc >= 0.0:
			var root := sqrt(disc)
			var t1 := (-b - root) / (2.0 * a)
			var t2 := (-b + root) / (2.0 * a)
			t = cap
			# Берём ближайшее положительное время не дальше потолка.
			if t1 > 0.02 and t1 < t:
				t = t1
			if t2 > 0.02 and t2 < t:
				t = t2
	var raw: Vector3 = origin + vel * t
	raw.y = player.global_position.y
	raw += _error(seed_id)
	var space := _space if _space is Node3D else player
	return clamp_ray(space as Node3D, player.global_position, raw)


## Луч от игрока к точке: при препятствии последняя свободная.
static func clamp_ray(space: Node3D, from: Vector3, to: Vector3) -> Vector3:
	var held := Steer.inside(to, 1.0)
	if space == null or not is_instance_valid(space):
		return held
	var world := space.get_world_3d()
	if world == null:
		return held
	var start := from
	start.y = Config.ENEMY_EYE_HEIGHT
	var finish := held
	finish.y = Config.ENEMY_EYE_HEIGHT
	var params := PhysicsRayQueryParameters3D.create(start, finish)
	params.collision_mask = Config.MASK_SOLID
	var hit := world.direct_space_state.intersect_ray(params)
	if hit.is_empty():
		return held
	var at: Vector3 = hit["position"]
	var dir := finish - start
	dir.y = 0.0
	if dir.length_squared() > 0.0001:
		at -= dir.normalized() * 0.2
	at.y = from.y
	return Steer.inside(at, 1.0)


## Небольшая ошибка, чтобы враг не целился идеально.
static func _error(seed_id: int) -> Vector3:
	# Псевдослучай из кода тела: угол полный круг, длина ошибки от трети до полной LEAD_ERROR.
	var n := (seed_id * 1103515245 + 12345) & 0x7fffffff
	var h := float(n) / 2147483647.0
	var ang := h * TAU
	var mag := Config.LEAD_ERROR * (0.35 + 0.65 * fmod(h * 9.17, 1.0))
	return Vector3(cos(ang), 0.0, sin(ang)) * mag
