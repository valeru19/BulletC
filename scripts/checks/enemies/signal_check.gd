## F3: знание по смежности комнат и волна сигнала по помещению.
## Проверка, в игру не входит. Читает tactics.gd и sense.gd. Эталон fsm_trace не трогает.
## Док: docs/ENEMIES.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает room_shape.gd.
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
## Подключает room_bench.gd.
const RoomBench := preload("res://scripts/world/room/room_bench.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает night.gd.
const NightScript := preload("res://scripts/world/night/night.gd")

## Число ошибок прогона.
var _bad := 0


func _init() -> void:
	call_deferred(&"_run")


## Собирает карту из трёх комнат и гоняет день, затем ночь.
func _run() -> void:
	var built := _map()
	if built.is_empty():
		push_error("нет карты из трёх комнат для сигнала")
		_bad += 1
		_done()
		return
	_pass(built, false)
	_pass(built, true)
	_done()


## Один проход: смежность, коридор, нет ложной волны, доставка, гибель источника.
func _pass(built: Dictionary, night_on: bool) -> void:
	var tag := "ночь" if night_on else "день"
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	RoomBench.stamp(world, built, false)
	var tactics := Node.new()
	tactics.set_script(TacticsScript)
	world.add_child(tactics)
	tactics.set_process(false)
	var span := maxi(14, int(built.get("span", 14)))
	tactics.call(
		&"bind",
		{
			"radius": span,
			"span": span,
			"mask": built.get("mask", { }),
			"cores": built.get("cores", { }),
			"corridor_walls": built.get("corridor_walls", []),
			"zone_of": built.get("zone_of", { }),
			"corridors": built.get("corridors", []),
			"rooms": built.get("rooms", []),
		}
	)
	var chain: PackedInt32Array = built.get("chain", PackedInt32Array())
	var rooms: Array = built.get("rooms", [])
	var halls: Array = built.get("corridors", [])
	var ia := chain[0]
	var ib := chain[1]
	var ic := chain[2]
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.add_to_group(&"player")
	world.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	player.hp = 900
	player.global_position = RoomShape.world_cell(_open(built, rooms[ia]), 0.9)
	tactics.call(&"set_player", player)
	var same_b := _make(tactics, world, RoomShape.world_cell(_open(built, rooms[ia]), 0.9) + Vector3(0.6, 0.0, 0.0))
	var adj_b := _make(tactics, world, RoomShape.world_cell(_open(built, rooms[ib]), 0.9))
	var far_b := _make(tactics, world, RoomShape.world_cell(_open(built, rooms[ic]), 0.9))
	var night: Node = null
	if night_on:
		night = Node.new()
		night.set_script(NightScript)
		world.add_child(night)
		night.set(&"test_on", true)
		night.call(&"begin")
		night.set(&"lamp_on", false)
	tactics.call(&"step")
	tactics.call(&"_apply_zone_knowledge", player)
	if not bool(tactics.call(&"knows_player", same_b)):
		push_error("%s: своя комната не знает позицию" % tag)
		_bad += 1
	if not bool(tactics.call(&"knows_player", adj_b)):
		push_error("%s: смежная комната не знает позицию" % tag)
		_bad += 1
	if bool(tactics.call(&"knows_player", far_b)):
		push_error("%s: дальняя комната знает без сигнала" % tag)
		_bad += 1
	var hall_ab: Dictionary = _hall_between(halls, ia, ib)
	if not hall_ab.is_empty():
		player.global_position = _hall_mid(hall_ab)
		tactics.call(&"step")
		var end_a := _make(tactics, world, RoomShape.world_cell(_open(built, rooms[ia]), 0.9) + Vector3(-0.8, 0.0, 0.0))
		var end_b := adj_b
		tactics.call(&"_apply_zone_knowledge", player)
		if not bool(tactics.call(&"knows_player", end_a)):
			push_error("%s: концевая комната коридора не знает" % tag)
			_bad += 1
		if not bool(tactics.call(&"knows_player", end_b)):
			push_error("%s: вторая концевая комната коридора не знает" % tag)
			_bad += 1
		if bool(tactics.call(&"knows_player", far_b)):
			push_error("%s: дальняя знает, когда игрок в коридоре" % tag)
			_bad += 1
		end_a.set(&"hp", 0)
		end_a.queue_free()
	player.global_position = RoomShape.world_cell(_open(built, rooms[ia]), 0.9)
	tactics.call(&"step")
	if night_on:
		## Живой взгляд/близко — это восприятие. На 2,6 с оставляем только дальнего без источника волны.
		same_b.set(&"hp", 0)
		adj_b.set(&"hp", 0)
		_pump(tactics, 2.6)
		if bool(tactics.call(&"knows_player", far_b)):
			push_error("%s: смежность сама запустила сигнал" % tag)
			_bad += 1
	if night_on:
		adj_b.set(&"hp", 30)
		same_b.global_position = player.global_position + Vector3(2.2, 0.0, 0.0)
		same_b.set(&"hp", 30)
		tactics.call(&"note_player_shot", player.global_position)
		var due_far := far_b.global_position.distance_to(same_b.global_position) / Config.SIGNAL_SPEED
		due_far = minf(due_far, Config.SIGNAL_MAX_DELAY)
		_pump(tactics, due_far + 0.15)
		if not bool(tactics.call(&"knows_player", far_b)):
			push_error("%s: после выстрела сигнал не дошёл" % tag)
			_bad += 1
		else:
			var mem: Dictionary = tactics.call(&"memory_of", far_b)
			if float(mem.get("spread", 0.0)) < 0.2:
				push_error("%s: слух пришёл без разброса" % tag)
				_bad += 1
		var last: Dictionary = tactics.call(&"memory_of", adj_b)
		var last_pos: Vector3 = last.get("pos", Vector3.ZERO)
		player.global_position = Vector3(90.0, 0.9, 90.0)
		_pump(tactics, 0.2)
		var after: Dictionary = tactics.call(&"memory_of", adj_b)
		if not bool(tactics.call(&"knows_player", adj_b)):
			## Ещё в зоне не был, last_known должен остаться хотя бы кадр.
			if after.is_empty():
				push_error("%s: last_known пропал сразу после ухода" % tag)
				_bad += 1
		elif last_pos.distance_to(after.get("pos", Vector3.ZERO) as Vector3) > 40.0:
			push_error("%s: last_known прыгнул за игроком вне зоны" % tag)
			_bad += 1
	else:
		var seer := _make(
			tactics,
			world,
			player.global_position + Vector3(0.6, 0.0, 0.0)
		)
		tactics.call(&"step")
		_pump(tactics, 0.05)
		seer.set(&"hp", 0)
		seer.queue_free()
		var near_c := _make(
			tactics,
			world,
			RoomShape.world_cell(_open(built, rooms[ic]), 0.9) + Vector3(0.4, 0.0, 0.0)
		)
		var t_near := -1.0
		var t_far := -1.0
		var acc := 0.0
		while acc < Config.SIGNAL_MAX_DELAY + 0.25:
			_pump(tactics, 0.05)
			acc += 0.05
			if t_near < 0.0 and bool(tactics.call(&"knows_player", near_c)):
				t_near = acc
			if t_far < 0.0 and bool(tactics.call(&"knows_player", far_b)):
				t_far = acc
			if t_near >= 0.0 and t_far >= 0.0:
				break
		if t_far < 0.0:
			push_error("%s: сигнал не дошёл после гибели источника" % tag)
			_bad += 1
		if t_far > Config.SIGNAL_MAX_DELAY + 0.05:
			push_error("%s: задержка сигнала %.2f больше потолка" % [tag, t_far])
			_bad += 1
		if t_near >= 0.0 and t_far >= 0.0 and t_near > t_far + 0.06:
			push_error("%s: дальний узнал раньше ближнего" % tag)
			_bad += 1
		if bool(tactics.call(&"knows_player", far_b)):
			var seen_mem: Dictionary = tactics.call(&"memory_of", far_b)
			if float(seen_mem.get("spread", 1.0)) > 0.15:
				push_error("%s: взгляд пришёл с разбросом слуха" % tag)
				_bad += 1
			if far_b.global_position.distance_to(player.global_position) > 0.5:
				var got: Vector3 = seen_mem.get("pos", Vector3.ZERO)
				if got.distance_to(RoomShape.world_cell(_open(built, rooms[ia]), 0.9)) > 3.5:
					push_error("%s: точка сигнала не у комнаты источника" % tag)
					_bad += 1
		near_c.queue_free()
	world.free()
	print("SIGNAL pass=%s bad=%d" % [tag, _bad])


## Крутит часы слуха без живой физики.
func _pump(tactics: Node, sec: float) -> void:
	var left := sec
	while left > 0.0001:
		var dt := minf(0.05, left)
		tactics.call(&"_tick_sense", dt)
		left -= dt


## Ищет линейную тройку комнат A–B–C.
func _map() -> Dictionary:
	for code: int in 120:
		var rng := RandomNumberGenerator.new()
		rng.seed = code * 19 + 3
		var built: Dictionary = Layout.make_arena(rng, 0, Config.ARENA_SIZE_SMALL, 2)
		var rooms: Array = built.get("rooms", [])
		var halls: Array = built.get("corridors", [])
		if rooms.size() < 3 or halls.size() < 2:
			continue
		var chain := _line(rooms.size(), halls)
		if chain.size() < 3:
			continue
		built["chain"] = chain
		return built
	return {}


## Три зоны, соединённые двумя коридорами подряд.
func _line(n: int, halls: Array) -> PackedInt32Array:
	var adj: Dictionary = {}
	for i: int in n:
		adj[i] = []
	for hall: Dictionary in halls:
		var a := int(hall.get("a", -1))
		var b := int(hall.get("b", -1))
		if a < 0 or b < 0 or a >= n or b >= n:
			continue
		(adj[a] as Array).append(b)
		(adj[b] as Array).append(a)
	for start: int in n:
		if (adj[start] as Array).is_empty():
			continue
		var prev := -1
		var cur := start
		var walk: PackedInt32Array = PackedInt32Array()
		walk.append(cur)
		while walk.size() < 3:
			var nxt := -1
			for hop: Variant in adj[cur]:
				var h := int(hop)
				if h == prev:
					continue
				nxt = h
				break
			if nxt < 0:
				break
			walk.append(nxt)
			prev = cur
			cur = nxt
		if walk.size() >= 3:
			return walk
	return PackedInt32Array()


## Коридор между двумя зонами.
func _hall_between(halls: Array, a: int, b: int) -> Dictionary:
	for hall: Dictionary in halls:
		var ha := int(hall.get("a", -1))
		var hb := int(hall.get("b", -1))
		if (ha == a and hb == b) or (ha == b and hb == a):
			return hall
	return {}


## Середина клеток коридора в мире.
func _hall_mid(hall: Dictionary) -> Vector3:
	var cells: Dictionary = hall.get("cells", { }) as Dictionary
	var sx := 0
	var sy := 0
	var n := 0
	for key: Variant in cells.keys():
		if key is Vector2i:
			var cell: Vector2i = key
			sx += cell.x
			sy += cell.y
			n += 1
	if n <= 0:
		return Vector3.ZERO
	return RoomShape.world_cell(Vector2i(sx / n, sy / n), 0.9)


## Свободная клетка внутри комнаты.
func _open(built: Dictionary, room: Dictionary) -> Vector2i:
	var mask: Dictionary = built.get("mask", { })
	var cell := Vector2i(
		int(room.get("x", 0)) + int(room.get("w", 4)) / 2,
		int(room.get("y", 0)) + int(room.get("h", 4)) / 2
	)
	if mask.has(cell):
		return cell
	for key: Variant in mask.keys():
		if key is Vector2i:
			return key
	return cell


## Боевик на точке, физика выключена.
func _make(tactics: Node, world: Node3D, at: Vector3) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[&"runner"]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", &"runner")
	body.set(&"hp", 30)
	body.set(&"speed", float(row["speed"]))
	body.position = at
	world.add_child(body)
	body.set_physics_process(false)
	body.set_process(false)
	tactics.call(&"register_body", body)
	return body


## Печатает итог и выходит.
func _done() -> void:
	print("SIGNAL bad=%d" % _bad)
	print("SIGNAL_EXIT %d" % (1 if _bad > 0 else 0))
	quit(1 if _bad > 0 else 0)
