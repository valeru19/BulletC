## Поле расстояний по клеткам сетки от игрока. Обычный ход и широкий проход. Фланг выключен.
## Не узел. tactics.gd (жетоны пачки) зовёт tick и force_rebuild. Своего _process нет.
## Док: docs/ENEMIES.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")

## Сколько раз поле уже пересчитывали.
var rebuilt: int = 0
## Длительность последнего tick в мс (замер фриза).
var last_ms: float = 0.0

## Сдвиг клеток сетки от центра.
var _shift := 0
## Ширина сетки в клетках.
var _w := 0
## Непроходимые клетки крупной сетки.
var _solid: PackedByteArray = PackedByteArray()
## Просвет клетки: ширина прохода.
var _width: PackedFloat32Array = PackedFloat32Array()
## Расстояние до игрока по обычному полю.
var _dist: PackedFloat32Array = PackedFloat32Array()
## Расстояние только по широким проходам.
var _dist_wide: PackedFloat32Array = PackedFloat32Array()
## Расстояние обхода, если фланг включён.
var _dist_flank: PackedFloat32Array = PackedFloat32Array()
## Штраф активной плиты и горящей лужи.
var _hazard: PackedFloat32Array = PackedFloat32Array()
## Ширина мелкой сетки просвета.
var _fine_w := 0
## Сдвиг мелкой сетки.
var _fine_shift := 0
## Непроходимые клетки мелкой сетки.
var _fine_solid: PackedByteArray = PackedByteArray()
## Дистанция до препятствия на мелкой сетке.
var _fine_dist: PackedFloat32Array = PackedFloat32Array()
## Клетка игрока на прошлом пересчёте.
var _player_cell := Vector2i(-99999, -99999)
## Накопитель до NAV_FLOW_TICK.
var _clock := 0.0
## Поле нужно пересчитать.
var _dirty := true
## Просвет нужно пересчитать после смены стен.
var _solids_dirty := true
## Клетки основного пути, штраф для фланга.
var _main_mark: PackedByteArray = PackedByteArray()


## Строит сетку по span, маске пола и ядрам. Все клетки сначала непроходимы.
func bind(span: int, shift: int, mask: Dictionary, cores: Dictionary) -> void:
	_shift = shift
	_w = span * 2 + 1
	var n := _w * _w
	_solid.resize(n)
	_solid.fill(1)
	_width.resize(n)
	_width.fill(0.0)
	_dist.resize(n)
	_dist_wide.resize(n)
	_dist_flank.resize(n)
	_hazard.resize(n)
	_hazard.fill(0.0)
	_main_mark.resize(n)
	var step := Config.NAV_CLEARANCE_STEP
	_fine_shift = int(round(float(span) * Config.GRID_STEP / step))
	_fine_w = _fine_shift * 2 + 1
	_fine_solid.resize(_fine_w * _fine_w)
	_fine_solid.fill(1)
	_fine_dist.resize(_fine_w * _fine_w)
	_fine_dist.fill(8.0)
	for z: int in range(-span, span + 1):
		for x: int in range(-span, span + 1):
			var raw := Vector2i(x, z)
			var i := _idx(_stored(raw))
			if i < 0:
				continue
			var floor_ok := mask.is_empty() or mask.has(raw)
			if floor_ok and not cores.has(raw):
				_solid[i] = 0
	_paint_fine_from_coarse()
	_solids_dirty = true
	_dirty = true
	_player_cell = Vector2i(-99999, -99999)


## Стены коридора в метрах, не клетки крупной сетки.
func apply_layout_walls(layout: Dictionary) -> void:
	for row: Dictionary in layout.get("corridor_walls", []):
		var a: Vector2 = row.get("min", Vector2.ZERO)
		var b: Vector2 = row.get("max", Vector2.ZERO)
		paint_rect(a, b, true)


## Стена или ящик в координатах мира: непроходимо для тела и для карты.
func mark_world(world: Vector3, blocked: bool) -> void:
	var i := _idx(_cell(world))
	if i < 0:
		return
	_solid[i] = 1 if blocked else 0
	_paint_fine_box(world, Config.GRID_STEP * 0.5, blocked)
	_solids_dirty = true
	_dirty = true


## Красит прямоугольник стен в метрах на мелкой сетке просвета.
func paint_rect(min_xz: Vector2, max_xz: Vector2, blocked: bool) -> void:
	var step := Config.NAV_CLEARANCE_STEP
	var x0 := mini(_fine_of(min_xz.x), _fine_of(max_xz.x))
	var x1 := maxi(_fine_of(min_xz.x), _fine_of(max_xz.x))
	var z0 := mini(_fine_of(min_xz.y), _fine_of(max_xz.y))
	var z1 := maxi(_fine_of(max_xz.y), _fine_of(min_xz.y))
	var bit := 1 if blocked else 0
	for z: int in range(z0, z1 + 1):
		for x: int in range(x0, x1 + 1):
			var j := _fine_idx(x, z)
			if j >= 0:
				_fine_solid[j] = bit
	_solids_dirty = true
	_dirty = true
	_sync_coarse_from_fine()


## Помечает поле грязным после слома или постановки укрытия.
func note_cover_change() -> void:
	_dirty = true
	_solids_dirty = true


## Сброс штрафа опасностей. Плиты и лужи просвет не сужают. Сам пересчёт не заказывает.
func clear_hazard_cost() -> void:
	if _hazard.size() > 0:
		_hazard.fill(0.0)


## Кладёт штраф опасности на клетку, если он больше уже записанного.
func add_hazard_world(world: Vector3, extra: float) -> void:
	var i := _idx(_cell(world))
	if i < 0:
		return
	if extra > _hazard[i]:
		_hazard[i] = extra


## Для стенда: задаёт просвет открытых клеток без пересчёта мелкой сетки.
func set_open_width(width: float) -> void:
	for i: int in _solid.size():
		if _solid[i] == 0:
			_width[i] = width
	_solids_dirty = false
	_dirty = true


## Пересчитывает поле, если сменилась клетка игрока, вышел тик или стены.
func tick(delta: float, player: Vector3, paint: Callable = Callable()) -> void:
	_clock += delta
	var cell := _cell(player)
	if cell != _player_cell:
		_dirty = true
	if _clock >= Config.NAV_FLOW_TICK:
		_dirty = true
		_clock = 0.0
	if not _dirty and not _solids_dirty:
		return
	var mark := Time.get_ticks_usec()
	if paint.is_valid():
		clear_hazard_cost()
		paint.call()
	if _solids_dirty:
		_fill_width()
		_solids_dirty = false
	_player_cell = _cell(player)
	_rebuild()
	_dirty = false
	rebuilt += 1
	last_ms = float(Time.get_ticks_usec() - mark) / 1000.0


## Полный пересчёт на загрузке комнаты, не в боевом кадре.
func force_rebuild(player: Vector3) -> void:
	var mark := Time.get_ticks_usec()
	if _solids_dirty:
		_fill_width()
		_solids_dirty = false
	_player_cell = _cell(player)
	_rebuild()
	_dirty = false
	rebuilt += 1
	last_ms = float(Time.get_ticks_usec() - mark) / 1000.0


## Расстояние клетки до игрока по выбранному полю.
func dist_at(world: Vector3, wide: bool = false, flank: bool = false) -> float:
	var i := _idx(_cell(world))
	if i < 0:
		return Config.NAV_INF
	if wide:
		return _dist_wide[i]
	if flank:
		return _dist_flank[i]
	return _dist[i]


## Просвет клетки в этой точке мира.
func passage_at(world: Vector3) -> float:
	var i := _idx(_cell(world))
	if i < 0:
		return 0.0
	return _width[i]


## До клетки есть путь по обычному или широкому полю.
func reachable(world: Vector3, wide: bool) -> bool:
	return dist_at(world, wide, false) < Config.NAV_INF * 0.5


## Следующая точка по убыванию выбранного поля расстояний.
func step_toward(from: Vector3, wide: bool = false, flank: bool = false) -> Vector3:
	return _step_field(from, _dist_wide if wide else (_dist_flank if flank else _dist))


## Шаг к точке без поля игрока: ночной поиск к последнему месту.
## Нет открытого соседа — остаёмся, не прыгаем на цель сквозь стену.
func step_to(from: Vector3, target: Vector3) -> Vector3:
	var here := _cell(from)
	var want := _cell(target)
	var i := _idx(here)
	if i < 0:
		return target
	var best := _manhattan(here, want)
	var pick := here
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx == 0 and dz == 0:
				continue
			if not _diag_ok(here, dx, dz):
				continue
			var nxt := Vector2i(here.x + dx, here.y + dz)
			var j := _idx(nxt)
			if j < 0 or _solid[j] != 0:
				continue
			var score := _manhattan(nxt, want)
			if score < best:
				best = score
				pick = nxt
	if pick == here:
		return from
	return _nudge_open(from, pick)


## Ближайшая открытая клетка: слот и пост не ставим в ящик и стену.
func snap_open(world: Vector3) -> Vector3:
	var cell := _cell(world)
	var i := _idx(cell)
	if i >= 0 and _solid[i] == 0:
		return clear_wall(world, Config.ENEMY_RADIUS + Config.NAV_SLOT_WALL_PAD)
	var open := _nearest_open(cell)
	var j := _idx(open)
	if j < 0 or _solid[j] != 0:
		return world
	var at := _world(open)
	at.y = world.y
	return clear_wall(at, Config.ENEMY_RADIUS + Config.NAV_SLOT_WALL_PAD)


## Отодвигает точку от грани стены/укрытия на pad, клетку не телепортирует.
func clear_wall(world: Vector3, pad: float) -> Vector3:
	var cell := _cell(world)
	var at := world
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var j := _idx(Vector2i(cell.x + d.x, cell.y + d.y))
		if j < 0 or _solid[j] != 0:
			var n := Vector3(float(d.x), 0.0, float(d.y))
			var face := _world(Vector2i(cell.x + d.x, cell.y + d.y)) - n * (Config.GRID_STEP * 0.5)
			face.y = world.y
			var dist := (at - face).dot(-n)
			if dist < pad:
				at += (-n) * (pad - dist)
	at.y = world.y
	return at


## Две ортогональные стены сразу: угол комнаты, не дверь и не одна стена.
func is_corner(world: Vector3) -> bool:
	var walls := _wall_dirs(world)
	var axis_x := false
	var axis_z := false
	for d: Vector2i in walls:
		if d.x != 0:
			axis_x = true
		if d.y != 0:
			axis_z = true
	return axis_x and axis_z


## Сдвиг из угла: от двух стен на pad, клетка остаётся на полу.
func uncorner(world: Vector3, pad: float) -> Vector3:
	var at := clear_wall(world, pad)
	var walls := _wall_dirs(at)
	if walls.size() < 2:
		return at
	var away := Vector3.ZERO
	for d: Vector2i in walls:
		away -= Vector3(float(d.x), 0.0, float(d.y))
	if away.length_squared() < 0.01:
		return at
	at += away.normalized() * pad
	at.y = world.y
	return clear_wall(at, pad)


## Стороны клетки, где стена или край сетки.
func _wall_dirs(world: Vector3) -> Array[Vector2i]:
	var cell := _cell(world)
	var out: Array[Vector2i] = []
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var j := _idx(Vector2i(cell.x + d.x, cell.y + d.y))
		if j < 0 or _solid[j] != 0:
			out.append(d)
	return out


## Соседняя открытая клетка с большим просветом, если путь к игроку не становится сильно длиннее.
func wider_step(from: Vector3) -> Vector3:
	var here := _cell(from)
	var i := _idx(here)
	if i < 0:
		return from
	var cur := _dist[i] if i < _dist.size() else Config.NAV_INF
	var best_w := -1.0
	var pick := here
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx == 0 and dz == 0:
				continue
			if not _diag_ok(here, dx, dz):
				continue
			var nxt := Vector2i(here.x + dx, here.y + dz)
			var j := _idx(nxt)
			if j < 0 or _solid[j] != 0:
				continue
			if _dist[j] > cur + 2.0:
				continue
			if _width[j] > best_w:
				best_w = _width[j]
				pick = nxt
	if pick == here:
		return from
	return _nudge_open(from, pick)


## Ближайшая клетка с просветом не уже NAV_NARROW_M.
func nearest_wide(world: Vector3) -> Vector3:
	var here := _cell(world)
	var best := here
	var best_d := 99
	for dz: int in range(-10, 11):
		for dx: int in range(-10, 11):
			var nxt := Vector2i(here.x + dx, here.y + dz)
			var j := _idx(nxt)
			if j < 0 or _solid[j] != 0:
				continue
			if _width[j] + 0.001 < Config.NAV_NARROW_M:
				continue
			var score := absi(dx) + absi(dz)
			if score < best_d:
				best_d = score
				best = nxt
	var at := _world(best)
	at.y = world.y
	return at


## Обход не длиннее основного пути больше чем в NAV_FLANK_STRETCH.
func flank_ok(from: Vector3) -> bool:
	var main := dist_at(from, false, false)
	var side := dist_at(from, false, true)
	if main >= Config.NAV_INF * 0.5 or side >= Config.NAV_INF * 0.5:
		return false
	return side <= main * Config.NAV_FLANK_STRETCH + 0.01


## Клетки у проёма: есть стена, есть открытые соседи, просвет достаточный.
func opening_posts() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i: int in _solid.size():
		if _solid[i] != 0:
			continue
		if not _is_opening(i):
			continue
		out.append(_world(Vector2i(i % _w, int(i / _w))))
	return out


## Посты проёмов в радиусе от точки.
func neighbor_posts(world: Vector3, radius: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for at: Vector3 in opening_posts():
		if at.distance_to(world) <= radius:
			out.append(at)
	return out


## Считает обычное поле, широкое и фланг, если фланг включён.
func _rebuild() -> void:
	var src := _idx(_nearest_open(_player_cell))
	_bfs(_dist, src, false, false)
	var wide_src := src
	var pi := _idx(_player_cell)
	if pi >= 0 and _width[pi] + 0.001 < Config.NAV_NARROW_M:
		wide_src = _idx(_cell(nearest_wide(_world(_player_cell))))
	_bfs(_dist_wide, wide_src, true, false)
	if Config.NAV_FLANK_ENABLE:
		_mark_main()
		_bfs(_dist_flank, src, false, true)
	else:
		_dist_flank.fill(Config.NAV_INF)
		_main_mark.fill(0)


## Обход в ширину от клетки игрока с шагом и штрафами.
func _bfs(field: PackedFloat32Array, src: int, wide_only: bool, penal: bool) -> void:
	field.fill(Config.NAV_INF)
	if src < 0:
		return
	field[src] = 0.0
	var q: Array[int] = [src]
	var cursor := 0
	while cursor < q.size():
		var i: int = q[cursor]
		cursor += 1
		var x := i % _w
		var y := int(i / _w)
		var base := field[i]
		for dz: int in [-1, 0, 1]:
			for dx: int in [-1, 0, 1]:
				if dx == 0 and dz == 0:
					continue
				if dx != 0 and dz != 0:
					var a := _at(x + dx, y)
					var b := _at(x, y + dz)
					if a < 0 or b < 0 or _solid[a] != 0 or _solid[b] != 0:
						continue
				var j := _at(x + dx, y + dz)
				if j < 0 or _solid[j] != 0:
					continue
				if wide_only and _width[j] + 0.001 < Config.NAV_NARROW_M:
					continue
				var step := 1.414 if dx != 0 and dz != 0 else 1.0
				if _hazard.size() > j:
					step += _hazard[j]
				if penal and _main_mark[j] != 0:
					step += Config.NAV_FLANK_PENALTY
				var nxt := base + step
				if nxt + 0.001 < field[j]:
					field[j] = nxt
					q.append(j)


## Помечает клетки основного спуска к игроку для штрафа фланга.
func _mark_main() -> void:
	_main_mark.fill(0)
	var seeds: Array[int] = []
	var mid := _w / 2
	for i: int in [1, mid, _w - 2]:
		for j: int in [1, _w - 2]:
			var a := _at(int(i), j)
			var b := _at(j, int(i))
			if a >= 0 and _solid[a] == 0:
				seeds.append(a)
			if b >= 0 and _solid[b] == 0:
				seeds.append(b)
	for start: int in seeds:
		var here := start
		var guard := 0
		while guard < _w * 2:
			guard += 1
			_main_mark[here] = 1
			if _dist[here] <= 0.5:
				break
			var nxt := here
			var best := _dist[here]
			var x := here % _w
			var y := int(here / _w)
			for dz: int in [-1, 0, 1]:
				for dx: int in [-1, 0, 1]:
					if dx == 0 and dz == 0:
						continue
					var j := _at(x + dx, y + dz)
					if j < 0 or _solid[j] != 0:
						continue
					if _dist[j] + 0.01 < best:
						best = _dist[j]
						nxt = j
			if nxt == here:
				break
			here = nxt


## Считает просвет каждой открытой клетки по мелкой сетке.
func _fill_width() -> void:
	_rebuild_fine_dist()
	for i: int in _solid.size():
		if _solid[i] != 0:
			_width[i] = 0.0
			continue
		_width[i] = _fine_width(_world(Vector2i(i % _w, int(i / _w))))


## Просвет как удвоенная дистанция до препятствия, минимум по соседям шага.
func _fine_width(at: Vector3) -> float:
	var d := _fine_clear(at)
	var step := Config.NAV_CLEARANCE_STEP
	for o: Vector2 in [Vector2(step, 0.0), Vector2(-step, 0.0), Vector2(0.0, step), Vector2(0.0, -step)]:
		d = minf(d, _fine_clear(Vector3(at.x + o.x, 0.0, at.z + o.y)))
	return minf(d * 2.0, 8.0)


## Дистанция мелкой клетки до ближайшего препятствия.
func _fine_clear(at: Vector3) -> float:
	var j := _fine_idx(_fine_of(at.x), _fine_of(at.z))
	if j < 0:
		return 0.0
	if _fine_dist.size() <= j:
		return 0.0
	return _fine_dist[j]


## Просвет по мелкой сетке двумя проходами: сначала вперёд, затем назад.
func _rebuild_fine_dist() -> void:
	var n := _fine_solid.size()
	if _fine_dist.size() != n:
		_fine_dist.resize(n)
	var inf := 8.0
	var step := Config.NAV_CLEARANCE_STEP
	for j: int in n:
		_fine_dist[j] = 0.0 if _fine_solid[j] != 0 else inf
	var w := _fine_w
	for z: int in w:
		for x: int in w:
			var j := z * w + x
			var d := _fine_dist[j]
			if x > 0:
				d = minf(d, _fine_dist[j - 1] + step)
			if z > 0:
				d = minf(d, _fine_dist[j - w] + step)
			_fine_dist[j] = d
	for z: int in range(w - 1, -1, -1):
		for x: int in range(w - 1, -1, -1):
			var j := z * w + x
			var d := _fine_dist[j]
			if x + 1 < w:
				d = minf(d, _fine_dist[j + 1] + step)
			if z + 1 < w:
				d = minf(d, _fine_dist[j + w] + step)
			_fine_dist[j] = d


## Переносит открытые клетки крупной сетки на мелкую.
func _paint_fine_from_coarse() -> void:
	_fine_solid.fill(1)
	for i: int in _solid.size():
		if _solid[i] != 0:
			continue
		var at := _world(Vector2i(i % _w, int(i / _w)))
		_paint_fine_box(at, Config.GRID_STEP * 0.49, false)


## Красит квадрат мелкой сетки вокруг точки.
func _paint_fine_box(at: Vector3, half: float, blocked: bool) -> void:
	var bit := 1 if blocked else 0
	var x0 := _fine_of(at.x - half)
	var x1 := _fine_of(at.x + half)
	var z0 := _fine_of(at.z - half)
	var z1 := _fine_of(at.z + half)
	for z: int in range(mini(z0, z1), maxi(z0, z1) + 1):
		for x: int in range(mini(x0, x1), maxi(x0, x1) + 1):
			var j := _fine_idx(x, z)
			if j >= 0:
				_fine_solid[j] = bit


## Если центр открытой крупной клетки на мелкой стене, клетка становится стеной.
func _sync_coarse_from_fine() -> void:
	for i: int in _solid.size():
		if _solid[i] != 0:
			continue
		var at := _world(Vector2i(i % _w, int(i / _w)))
		if _fine_solid[_fine_idx(_fine_of(at.x), _fine_of(at.z))] != 0:
			_solid[i] = 1


## Сосед с меньшим значением поля. Нет соседа — остаёмся на месте.
func _step_field(from: Vector3, field: PackedFloat32Array) -> Vector3:
	var here := _cell(from)
	var i := _idx(here)
	if i < 0:
		return from
	var best := field[i]
	var pick := here
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx == 0 and dz == 0:
				continue
			if not _diag_ok(here, dx, dz):
				continue
			var nxt := Vector2i(here.x + dx, here.y + dz)
			var j := _idx(nxt)
			if j < 0 or _solid[j] != 0:
				continue
			if field[j] + 0.01 < best:
				best = field[j]
				pick = nxt
	if pick == here:
		return from
	return _nudge_open(from, pick)


## Клетка у стены с несколькими открытыми соседями и достаточным просветом.
func _is_opening(i: int) -> bool:
	var x := i % _w
	var y := int(i / _w)
	var wall := 0
	var open := 0
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var j := _at(x + d.x, y + d.y)
		if j < 0:
			continue
		if _solid[j] != 0:
			wall += 1
		else:
			open += 1
	return wall >= 1 and open >= 2 and _width[i] + 0.001 >= 1.6


## Диагональ разрешена, если оба ортогональных соседа открыты.
func _diag_ok(here: Vector2i, dx: int, dz: int) -> bool:
	if dx == 0 or dz == 0:
		return true
	var a := _idx(Vector2i(here.x + dx, here.y))
	var b := _idx(Vector2i(here.x, here.y + dz))
	return a >= 0 and b >= 0 and _solid[a] == 0 and _solid[b] == 0


## Ближайшая открытая клетка, если текущая стена.
func _nearest_open(cell: Vector2i) -> Vector2i:
	var i := _idx(cell)
	if i >= 0 and _solid[i] == 0:
		return cell
	var best := cell
	var best_s := 99
	for dz: int in range(-6, 7):
		for dx: int in range(-6, 7):
			var nxt := Vector2i(cell.x + dx, cell.y + dz)
			var j := _idx(nxt)
			if j < 0 or _solid[j] != 0:
				continue
			var s := absi(dx) + absi(dz)
			if s < best_s:
				best_s = s
				best = nxt
	return best


## Клетка со сдвигом от центра сетки.
func _stored(raw: Vector2i) -> Vector2i:
	return Vector2i(raw.x + _shift, raw.y + _shift)


## Клетка сетки под точкой мира.
func _cell(world: Vector3) -> Vector2i:
	return _stored(
		Vector2i(int(round(world.x / Config.GRID_STEP)), int(round(world.z / Config.GRID_STEP)))
	)


## Центр клетки в координатах мира.
func _world(cell: Vector2i) -> Vector3:
	return Vector3(
		float(cell.x - _shift) * Config.GRID_STEP,
		0.0,
		float(cell.y - _shift) * Config.GRID_STEP,
	)


## Сдвигает точку пути на радиус тела + NAV_CORNER_MARGIN от выпуклого угла и стены.
func _nudge_open(from: Vector3, cell: Vector2i) -> Vector3:
	var at := _world(cell)
	at.y = from.y
	var pad := Config.ENEMY_RADIUS + Config.NAV_CORNER_MARGIN
	var shift := Vector3.ZERO
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var j := _idx(Vector2i(cell.x + d.x, cell.y + d.y))
		if j < 0 or _solid[j] != 0:
			shift -= Vector3(float(d.x), 0.0, float(d.y)) * pad
	at += shift
	var from_cell := _cell(from)
	var dx := cell.x - from_cell.x
	var dz := cell.y - from_cell.y
	if absi(dx) + absi(dz) == 1:
		var sides: Array[Vector2i] = [Vector2i(-dz, dx), Vector2i(dz, -dx)]
		for side: Vector2i in sides:
			var behind := _idx(Vector2i(from_cell.x + side.x, from_cell.y + side.y))
			var ahead := _idx(Vector2i(cell.x + side.x, cell.y + side.y))
			if behind >= 0 and _solid[behind] != 0 and (ahead < 0 or _solid[ahead] == 0):
				at -= Vector3(float(side.x), 0.0, float(side.y)) * pad
	return at


## Индекс клетки в плоских массивах. Вне сетки — минус один.
func _idx(cell: Vector2i) -> int:
	if cell.x < 0 or cell.y < 0 or cell.x >= _w or cell.y >= _w:
		return -1
	return cell.y * _w + cell.x


## Индекс клетки по координатам сетки.
func _at(x: int, y: int) -> int:
	return _idx(Vector2i(x, y))


## Индекс мелкой сетки по метру.
func _fine_of(m: float) -> int:
	return int(round(m / Config.NAV_CLEARANCE_STEP)) + _fine_shift


## Индекс мелкой клетки. Вне сетки — минус один.
func _fine_idx(x: int, z: int) -> int:
	if x < 0 or z < 0 or x >= _fine_w or z >= _fine_w:
		return -1
	return z * _fine_w + x


## Манхэттенская дистанция двух клеток.
func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)
