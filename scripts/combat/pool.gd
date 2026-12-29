## Склад пуль: выдаёт свободное тело на выстрел и принимает его обратно после полёта.
## extends Node. Создаёт main.gd; тела собирает фабрика пули; урон считают bullet.gd и harm.gd.
## Док: docs/IMPLEMENTED.md › Оружие
extends Node

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")

## Потолок числа тел на складе.
var _limit: int = 0
## Фабрика тела пули. Её задаёт setup (настройка склада).
var _factory: Callable = Callable()
## Пули, которые сейчас в полёте.
var _live: Array[Node] = []
## Пули, которые лежат на стоянке и ждут выдачи.
var _idle: Array[Node] = []
## Пуля, у которой сейчас считается попадание. Её нельзя выдать снова.
var _resolving: Node = null
## Сколько раз чужой выстрел не получил пулю из‑за потолка чужих пуль.
var enemy_skips: int = 0


## Задаёт потолок склада и фабрику тела пули. Сами тела создаёт acquire (взять пулю) или prewarm (прогрев).
func setup(limit: int, factory: Callable) -> void:
	_limit = limit
	_factory = factory


## Пуля сейчас в разборе попадания, её нельзя выдать снова.
func mark_resolving(body: Node) -> void:
	_resolving = body


## Разбор попадания кончился.
func clear_resolving(body: Node) -> void:
	if _resolving == body:
		_resolving = null


## Берёт свободную пулю, создаёт новую до потолка или переиспользует самую старую в полёте.
func acquire() -> Node:
	var body: Node = null
	if not _idle.is_empty():
		body = _idle.pop_back()
	elif _live.size() < _limit:
		body = _factory.call() as Node
	elif not _live.is_empty() and _live[0] != _resolving:
		body = _live[0]
		_live.remove_at(0)
	else:
		return null
	if body == null:
		return null
	_live.append(body)
	body.set_physics_process(true)
	return body


## Сколько чужих пуль сейчас в полёте.
func enemy_live() -> int:
	var count := 0
	for body: Node in _live:
		if body != null and body.get(&"from_player") == false:
			count += 1
	return count


## Есть ли место под чужую пулю. Нет — счётчик пропуска растёт, выстрел не получает тело.
func try_enemy_slot() -> bool:
	if enemy_live() >= Config.ENEMY_BULLET_CAP:
		enemy_skips += 1
		return false
	return true


## Гасит все летящие пули, когда помещение или операция кончились.
func disarm() -> void:
	var live: Array[Node] = _live.duplicate()
	for body: Node in live:
		release(body)


## Стенд fsm_trace: сразу на стоянку, без отложенного вызова. Игра зовёт disarm (гашение пуль).
func drain() -> void:
	_resolving = null
	enemy_skips = 0
	var live: Array[Node] = _live.duplicate()
	_live.clear()
	for body: Node in live:
		if body == null:
			continue
		if not _idle.has(body):
			_idle.append(body)
		_park_now(body)


## Возвращает пулю на стоянку склада. Пулю в разборе попадания не трогает.
func release(body: Node) -> void:
	if body == null or body == _resolving:
		return
	var index: int = _live.find(body)
	if index >= 0:
		_live.remove_at(index)
	if not _idle.has(body):
		_idle.append(body)
	_park_now.call_deferred(body)


## Создаёт пачку пуль заранее, чтобы первый выстрел не собирал сетку.
func prewarm(count: int) -> void:
	for _i: int in count:
		if _idle.size() + _live.size() >= _limit:
			return
		var body: Node = _factory.call() as Node
		if body == null:
			return
		_idle.append(body)
		_park_now(body)


## Прячет пулю на стоянке. Сейчас сразу зовёт _park_now (прятать сразу).
func _park(body: Node) -> void:
	_park_now(body)


## Прячет пулю сразу: выключает шаг, сетку и столкновение, уносит под арену.
func _park_now(body: Node) -> void:
	if body == null or _live.has(body):
		return
	body.set_physics_process(false)
	if body is Node3D:
		(body as Node3D).visible = false
		(body as Node3D).position = Config.POOL_PARK_POSITION
	if body is CollisionObject3D:
		var object := body as CollisionObject3D
		object.collision_layer = 0
		object.collision_mask = 0
	for child in body.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = true
