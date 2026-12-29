## Транзит через два коридора без остановок и разворотов. Стая в проёме.
## Проверка, в игру не входит. Ближе порога боя собаки расходятся по слотам.
## Док: docs/ENEMIES.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
## Подключает room_shape.gd.
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")

## Постоянная проверки: метры.
const STEP_M := 0.55
## Постоянная проверки: секунды.
const STOP_S := 0.2
## Порог резкого поворота, градусы.
const TURN_DEG := 90.0
## Служебное поле стенда проверки.
const DT := 1.0 / 60.0


## Берёт карту, гоняет дальний ход, стаю в проёме и веер слотов.
func _process(_delta: float) -> bool:
	var bad := 0
	var built := _pick()
	if built.is_empty():
		push_error("нет карты с тремя комнатами и двумя коридорами")
		print("TRANSIT_RUSH bad=1")
		print("TRANSIT_RUSH_EXIT 1")
		quit(1)
		return true
	bad += _far_run(built)
	bad += _pack_hall(built)
	bad += _fan(built)
	print("TRANSIT_RUSH bad=%d" % bad)
	if bad != 0:
		quit(1)
	else:
		print("TRANSIT_RUSH_EXIT 0")
		quit(0)
	return true


## Ищет карту с двумя коридорами.
func _pick() -> Dictionary:
	for biome: int in 3:
		for code: int in 80:
			var rng := RandomNumberGenerator.new()
			rng.seed = code * 17 + biome * 1009 + 3
			var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
			var rooms: Array = built.get("rooms", [])
			var halls: Array = built.get("corridors", [])
			if rooms.size() < 3 or halls.size() < 2:
				continue
			var a := _open_in_room(built, rooms[0])
			var b := _open_in_room(built, rooms[rooms.size() - 1])
			if a == Vector2i(999, 999) or b == Vector2i(999, 999):
				continue
			var pa := RoomShape.world_cell(a, 0.9)
			var pb := RoomShape.world_cell(b, 0.9)
			if pa.distance_to(pb) < Config.TRANSIT_DIST + 8.0:
				continue
			print(
				"TRANSIT_RUSH map biome=%d code=%d rooms=%d halls=%d dist=%.1f"
				% [biome, code, rooms.size(), halls.size(), pa.distance_to(pb)]
			)
			return built
	return { }


## Тело проходит два коридора без долгой остановки.
func _far_run(built: Dictionary) -> int:
	var rooms: Array = built.get("rooms", [])
	var player_cell := _open_in_room(built, rooms[0])
	var spawn_cell := _open_in_room(built, rooms[rooms.size() - 1])
	var pack := _boot(built, player_cell, [{ "cell": spawn_cell, "kind": &"runner" }])
	var body: Node3D = pack["bodies"][0]
	var player: Node3D = pack["player"]
	var tactics: Node = pack["tactics"]
	var world: Node = pack["world"]
	var still := 0.0
	var last_dir := Vector3.ZERO
	var frames := 0
	var max_frames := 480
	var turns := 0
	var stops := 0
	var reached := false
	while frames < max_frames:
		frames += 1
		var dist := body.global_position.distance_to(player.global_position)
		if dist <= Config.TRANSIT_DIST:
			reached = true
			break
		var moved := _step_body(tactics, body)
		if not Steer.rush_mode(body, player):
			push_error("транзит снялся слишком рано dist=%.1f" % dist)
			world.free()
			return 1
		if moved.length() < 0.05:
			still += DT
			if still > STOP_S:
				stops += 1
				break
		else:
			still = 0.0
			if last_dir.length() > 0.12 and moved.length() > 0.12:
				var ang := rad_to_deg(last_dir.angle_to(moved))
				if ang > TURN_DEG:
					turns += 1
					break
			last_dir = moved
	var dist_end := body.global_position.distance_to(player.global_position)
	print(
		"TRANSIT_RUSH far frames=%d dist=%.1f stops=%d turns=%d reached=%s"
		% [frames, dist_end, stops, turns, str(reached)]
	)
	world.free()
	if stops > 0:
		push_error("остановка дольше 0,2 с на транзите")
		return 1
	if turns > 0:
		push_error("разворот больше 90° на транзите")
		return 1
	if not reached:
		push_error("не дошёл до TRANSIT_DIST")
		return 1
	return 0


## Стая в проёме не запирает коридор.
func _pack_hall(built: Dictionary) -> int:
	var halls: Array = built.get("corridors", [])
	var rooms: Array = built.get("rooms", [])
	var cells: Array[Vector2i] = []
	for hall: Dictionary in halls:
		for cell: Vector2i in (hall.get("cells", { }) as Dictionary).keys():
			if _walkable(built, cell):
				cells.append(cell)
		if cells.size() >= 3:
			break
		cells.clear()
	if cells.size() < 3:
		push_error("нет коридора на три собаки")
		return 1
	var player_cell := _open_in_room(built, rooms[0])
	var rows: Array = []
	for i: int in 3:
		rows.append({ "cell": cells[i], "kind": &"swarm" })
	var pack := _boot(built, player_cell, rows)
	var bodies: Array = pack["bodies"]
	var tactics: Node = pack["tactics"]
	var world: Node = pack["world"]
	var still: PackedFloat32Array = PackedFloat32Array()
	still.resize(3)
	var start: PackedFloat32Array = PackedFloat32Array()
	start.resize(3)
	var player: Node3D = pack["player"]
	for i: int in 3:
		start[i] = (bodies[i] as Node3D).global_position.distance_to(player.global_position)
	var jammed := false
	for _f: int in 180:
		for i: int in 3:
			var body: Node3D = bodies[i]
			var moved := _step_body(tactics, body)
			var posted: Variant = tactics.call(&"goal", body)
			var dest_far := true
			if posted is Vector3:
				var d: Vector3 = posted
				d.y = body.global_position.y
				dest_far = d.distance_to(body.global_position) > 1.2
			if dest_far and moved.length() < 0.05:
				still[i] += DT
			else:
				still[i] = 0.0
			if still[i] > STOP_S:
				jammed = true
	var closer := 0
	for i: int in 3:
		var now := (bodies[i] as Node3D).global_position.distance_to(player.global_position)
		if now + 0.4 < start[i]:
			closer += 1
	print("TRANSIT_RUSH pack jammed=%s closer=%d" % [str(jammed), closer])
	world.free()
	if jammed:
		push_error("стая застряла в проёме")
		return 1
	if closer < 3:
		push_error("стая не прошла проём")
		return 1
	return 0


## Ближе порога боя собаки расходятся по слотам.
func _fan(built: Dictionary) -> int:
	var rooms: Array = built.get("rooms", [])
	var player_cell := _open_in_room(built, rooms[0])
	var ring := _ring_in_room(built, rooms[0], player_cell, 3)
	if ring.size() < 3:
		push_error("нет трёх клеток веера в комнате")
		return 1
	var rows: Array = []
	for i: int in 3:
		rows.append({ "cell": ring[i], "kind": &"swarm" })
	var pack := _boot(built, player_cell, rows)
	var bodies: Array = pack["bodies"]
	var player: Node3D = pack["player"]
	var tactics: Node = pack["tactics"]
	var world: Node = pack["world"]
	for body: Node3D in bodies:
		body.set_meta(&"rush", false)
		body.global_position.y = 0.9
	for _f: int in 8:
		for body: Node3D in bodies:
			body.set_meta(&"rush", false)
		tactics.call(&"_tick_nav", 1.0)
		tactics.call(&"step")
	var angs: Array[float] = []
	var rads: Array[float] = []
	for body: Node3D in bodies:
		if Steer.rush_mode(body, player):
			world.free()
			push_error("собака вблизи осталась в транзите")
			return 1
		var posted: Variant = tactics.call(&"goal", body)
		if not (posted is Vector3):
			world.free()
			push_error("нет слота веера")
			return 1
		var dest: Vector3 = posted
		var off := dest - player.global_position
		off.y = 0.0
		var rad := off.length()
		rads.append(rad)
		angs.append(atan2(off.x, off.z))
	angs.sort()
	var min_gap := TAU
	for i: int in angs.size():
		var nxt := (i + 1) % angs.size()
		var gap := angs[nxt] - angs[i]
		if nxt == 0:
			gap = angs[nxt] + TAU - angs[i]
		min_gap = minf(min_gap, gap)
	var rad_ok := true
	for rad: float in rads:
		if rad < Config.SWARM_SLOT_MIN - 0.4 or rad > Config.SWARM_SLOT_MAX + 0.8:
			rad_ok = false
	print(
		"TRANSIT_RUSH fan min_gap_deg=%.1f rads=%s"
		% [rad_to_deg(min_gap), str(rads)]
	)
	world.free()
	if min_gap < deg_to_rad(40.0):
		push_error("веер слотов слишком узкий")
		return 1
	if not rad_ok:
		push_error("радиус слотов собак вне 1,5–3 м")
		return 1
	return 0


## Ставит мир, тактику, героя и тела.
func _boot(built: Dictionary, player_cell: Vector2i, rows: Array) -> Dictionary:
	var world := Node3D.new()
	root.add_child(world)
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
		}
	)
	var player := Node3D.new()
	world.add_child(player)
	player.global_position = RoomShape.world_cell(player_cell, 0.9)
	tactics.call(&"set_player", player)
	tactics.call(&"_tick_nav", 1.0)
	var bodies: Array[Node3D] = []
	for row: Dictionary in rows:
		var body := Node3D.new()
		body.set_meta(&"hp", 10)
		body.set_meta(&"kind", row["kind"])
		world.add_child(body)
		body.global_position = RoomShape.world_cell(row["cell"], 0.9)
		body.set_meta(&"tactics", tactics)
		tactics.call(&"register_body", body)
		bodies.append(body)
	tactics.call(&"step")
	return { "world": world, "tactics": tactics, "player": player, "bodies": bodies }


## Один шаг тактики и цель тела.
func _step_body(tactics: Node, body: Node3D) -> Vector3:
	tactics.call(&"_tick_nav", 0.35)
	tactics.call(&"step")
	var posted: Variant = tactics.call(&"goal", body)
	if not (posted is Vector3):
		return Vector3.ZERO
	var dest: Vector3 = posted
	dest.y = body.global_position.y
	var before := body.global_position
	var step: Vector3 = dest - before
	step.y = 0.0
	if step.length() > 0.05:
		body.global_position += step.limit_length(STEP_M)
	var moved := body.global_position - before
	moved.y = 0.0
	return moved


## Свободная клетка комнаты.
func _open_in_room(built: Dictionary, room: Dictionary) -> Vector2i:
	var mask: Dictionary = built.get("mask", { })
	var cores: Dictionary = built.get("cores", { })
	var cx := int(room["x"]) + int(room["w"]) / 2
	var cz := int(room["z"]) + int(room["h"]) / 2
	var mid := Vector2i(cx, cz)
	if _walkable(built, mid):
		return mid
	for z: int in range(int(room["z"]), int(room["z"]) + int(room["h"])):
		for x: int in range(int(room["x"]), int(room["x"]) + int(room["w"])):
			var cell := Vector2i(x, z)
			if mask.has(cell) and not cores.has(cell):
				return cell
	return Vector2i(999, 999)


## Клетка пола без ядра укрытия.
func _walkable(built: Dictionary, cell: Vector2i) -> bool:
	var mask: Dictionary = built.get("mask", { })
	var cores: Dictionary = built.get("cores", { })
	return mask.has(cell) and not cores.has(cell)


## Три клетки той же комнаты на 3–5 м от игрока, для веера слотов.
func _ring_in_room(
	built: Dictionary, room: Dictionary, origin: Vector2i, need: int
) -> Array[Vector2i]:
	var zone: Dictionary = built.get("zone_of", { })
	var zid := int(zone.get(origin, 0))
	var picked: Array[Vector2i] = []
	for z: int in range(int(room["z"]), int(room["z"]) + int(room["h"])):
		for x: int in range(int(room["x"]), int(room["x"]) + int(room["w"])):
			var cell := Vector2i(x, z)
			if not _walkable(built, cell):
				continue
			if int(zone.get(cell, -1)) != zid:
				continue
			var d := RoomShape.world_cell(cell, 0.9).distance_to(RoomShape.world_cell(origin, 0.9))
			if d < 3.2 or d > 5.4:
				continue
			var far_ok := true
			for other: Vector2i in picked:
				if cell == other or cell.distance_to(other) < 2:
					far_ok = false
					break
			if not far_ok:
				continue
			picked.append(cell)
			if picked.size() >= need:
				return picked
	return picked
