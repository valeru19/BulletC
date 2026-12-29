## Сетка помещения и учёт тел: клетки твёрдости, путь в обход ящиков. Жетоны удара сюда не входят.
## Узел сцены. tactics.gd (жетоны пачки) наследует этот файл. Ключи учёта — Steer.nid.
## Док: docs/ENEMIES.md
extends Node

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")

## Сколько путей уже построено за жизнь узла.
var paths_built: int = 0

## Сетка AStarGrid2D помещения.
var _grid: AStarGrid2D
## Сдвиг клеток, чтобы отрицательные координаты попали в сетку.
var _shift: int = 0
## Тела на учёте тактики.
var _bodies: Array = []
## Текущий командир объекта, отдельно от рядовых.
var _boss: Node = null
## Укрытия на учёте.
var _covers: Array = []
## Тело уже регистрировали.
var _known: Dictionary = { }
## Тело уже получило роль на этом шаге.
var _rated: Dictionary = { }
## Желаемая точка тела.
var _wish: Dictionary = { }
## Жетон ближнего удара.
var _melee: Dictionary = { }
## Жетон выстрела.
var _shots: Dictionary = { }
## Клетки пути тела.
var _paths: Dictionary = { }
## Сколько раз путь тела пересчитывали.
var _stamps: Dictionary = { }
## Пост стрелка нужно сменить.
var _post_dirty: Dictionary = { }
## Тело в паре с гранатомётчиком.
var _favored: Dictionary = { }
## Угол слота давления.
var _slot_ang: Dictionary = { }
## Угол поста огня.
var _fire_ang: Dictionary = { }
## Дистанция поста огня.
var _fire_rad: Dictionary = { }
## Пробы скорости и укрытия игрока за окно тактики.
var _samples: Array = []
## Тело игрока.
var _player: Node3D
## Подмена опасности перезарядки для проверок. Отрицательное — брать с оружия.
var _danger_override: float = -1.0
## Ответ тактики: press (натиск), hide (укрытие), still (стойка), circle (круг).
var _mode: StringName = &"press"
## Накопитель до следующего step.
var _clock: float = 0.0
## Угол вращения кольца танков и фланга.
var _spin: float = 0.0
## Курсор очереди пересчёта путей.
var _cursor: int = 0


## Сбрасывает учёт тел и проб игрока. Новая сетка помещения не тащит прошлую комнату.
func reset_roster() -> void:
	_bodies.clear()
	_boss = null
	_known.clear()
	_rated.clear()
	_wish.clear()
	_melee.clear()
	_shots.clear()
	_paths.clear()
	_stamps.clear()
	_post_dirty.clear()
	_favored.clear()
	_slot_ang.clear()
	_fire_ang.clear()
	_fire_rad.clear()
	_samples.clear()
	_mode = &"press"
	_clock = 0.0
	_spin = 0.0
	_cursor = 0


## Пересчитывает несколько путей за шаг, не все сразу.
func _refresh_paths() -> void:
	var pending: Array = []
	for body: Variant in _bodies:
		if not _alive_spatial(body):
			continue
		var id: int = Steer.nid(body)
		if not _wish.has(id):
			continue
		var wish: Vector3 = _wish[id]
		if _player != null:
			var dist := (body as Node3D).global_position.distance_to(_player.global_position)
			var far := dist > Config.NAV_FAR
			if not far:
				continue
		if _line_open((body as Node3D).global_position, wish):
			continue
		pending.append(body)
	if pending.is_empty():
		return
	var start := _cursor % pending.size()
	_cursor += 1
	var built := 0
	for index: int in pending.size():
		if built >= Config.PATHS_PER_TICK:
			break
		var body: Node = pending[(start + index) % pending.size()]
		var id: int = Steer.nid(body)
		var age := int(_stamps.get(id, 0))
		if age > 0 and (id + _cursor) % 3 != 0 and _paths.has(id):
			continue
		_build_path(body)
		built += 1


## Строит путь одного тела по клеткам до его точки.
func _build_path(body: Node) -> void:
	paths_built += 1
	var id: int = Steer.nid(body)
	_stamps[id] = int(_stamps.get(id, 0)) + 1
	if _grid == null or not _wish.has(id):
		return
	var wish: Vector3 = _wish[id]
	var start := _nearest_open(_cell((body as Node3D).global_position))
	var finish := _nearest_open(_cell(wish))
	if not _inside(start) or not _inside(finish):
		return
	if _grid.is_point_solid(start) or _grid.is_point_solid(finish):
		return
	_paths[id] = _grid.get_id_path(start, finish)


## Ближняя проходимая клетка, если точка попала в ящик.
func _nearest_open(cell: Vector2i) -> Vector2i:
	if _inside(cell) and not _grid.is_point_solid(cell):
		return cell
	var best := cell
	var best_score := 99
	for dz: int in range(-4, 5):
		for dx: int in range(-4, 5):
			var next := Vector2i(cell.x + dx, cell.y + dz)
			if not _inside(next) or _grid.is_point_solid(next):
				continue
			var score := absi(dx) + absi(dz)
			if score < best_score:
				best_score = score
				best = next
	return best


## Следующая точка пути, к которой тело ещё не пришло.
func _waypoint(body: Node3D, path: PackedVector2Array) -> Vector3:
	var here := _cell(body.global_position)
	var index := 0
	for i: int in path.size():
		if Vector2i(path[i]) == here:
			index = i
	var next := mini(index + 1, path.size() - 1)
	var point := _world(Vector2i(path[next]))
	if body.global_position.distance_to(point) < 0.45 and next + 1 < path.size():
		point = _world(Vector2i(path[next + 1]))
	return point


## По прямой до цели нет ящика, путь не нужен.
func _line_open(from: Vector3, to: Vector3) -> bool:
	if _grid == null:
		return true
	var cells := _segment(_cell(from), _cell(to))
	for cell: Vector2i in cells:
		if not _inside(cell):
			return false
		if cell == cells[0] or cell == cells[cells.size() - 1]:
			continue
		if _grid.is_point_solid(cell):
			return false
	return true


## Клетки отрезка по сетке.
func _segment(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var x := a.x
	var z := a.y
	var dx := absi(b.x - a.x)
	var dz := absi(b.y - a.y)
	var sx := 1 if a.x < b.x else -1
	var sz := 1 if a.y < b.y else -1
	var err := dx - dz
	for _step: int in dx + dz + 1:
		cells.append(Vector2i(x, z))
		if x == b.x and z == b.y:
			break
		var doubled := err * 2
		var step_x := doubled > -dz
		var step_z := doubled < dx
		if step_x and step_z:
			cells.append(Vector2i(x + sx, z))
			cells.append(Vector2i(x, z + sz))
		if step_x:
			err -= dz
			x += sx
		if step_z:
			err += dx
			z += sz
	return cells


## Ссылка ещё в дереве. До `is` / `as` / полей.
func _ok(body: Variant) -> bool:
	return body != null and is_instance_valid(body)


## У тела ещё есть здоровье. Variant: освобождённый Object нельзя передать как Node.
func _alive(body: Variant) -> bool:
	if not _ok(body):
		return false
	var node := body as Object
	var value = node.get("hp")
	if value == null and body is Node:
		value = (body as Node).get_meta(&"hp", 1)
	if value == null:
		return false
	return int(value) > 0


## Живое тело в мире: сначала здоровье, потом `is Node3D`.
func _alive_spatial(body: Variant) -> bool:
	if not _alive(body):
		return false
	return body is Node3D


## Помечает клетку непроходимой.
func _solid(cell: Vector2i) -> void:
	if _grid != null and _inside(cell):
		_grid.set_point_solid(cell, true)


## Клетка внутри сетки помещения.
func _inside(cell: Vector2i) -> bool:
	return _grid != null and _grid.region.has_point(cell)


## Клетка сетки под точкой мира.
func _cell(world: Vector3) -> Vector2i:
	return _stored(
		Vector2i(int(round(world.x / Config.GRID_STEP)), int(round(world.z / Config.GRID_STEP)))
	)


## Клетка в координатах сетки, со сдвигом от центра.
func _stored(raw: Vector2i) -> Vector2i:
	return Vector2i(raw.x + _shift, raw.y + _shift)


## Точка мира в центре клетки.
func _world(cell: Vector2i) -> Vector3:
	return Vector3(
		float(cell.x - _shift) * Config.GRID_STEP,
		0.0,
		float(cell.y - _shift) * Config.GRID_STEP,
	)
