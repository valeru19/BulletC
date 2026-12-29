## Жетоны ближнего и дальнего удара, слоты окружения и посты огня. Командир объекта в сетку не встаёт.
## Узел tactics, extends tactics_grid.gd. Дальний ход — nav_field.gd, слух — sense.gd, комнаты — room_control.gd.
## Док: docs/ENEMIES.md
extends "res://scripts/world/tactics/tactics_grid.gd"

## Подключает predict.gd (упреждение хода игрока).
const Predict := preload("res://scripts/actors/enemies/core/predict.gd")
## Подключает nav_field.gd.
const NavField := preload("res://scripts/world/tactics/nav_field.gd")
## Подключает room_control.gd.
const RoomControl := preload("res://scripts/world/tactics/room_control.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает sense.gd.
const Sense := preload("res://scripts/world/tactics/sense.gd")

## Низкие укрытия, за которыми можно стоять.
var _low_covers: Array = []
## Точки вокруг низких укрытий.
var _low_posts: Array = []
## Тела, которым разрешён обход флангом.
var _flank: Dictionary = {}
## Поле расстояний nav_field.
var _nav: RefCounted
## Посты у проёмов коридоров.
var _opening_posts: Array[Vector3] = []
## Счётчик пересчётов поля на прошлом step.
var _nav_rebuilds := 0
## Удерживаемый пост стрелка.
var _hold_goal: Dictionary = {}
## Когда пост стрелка был записан.
var _hold_at: Dictionary = {}
## До какого времени тело обыскивает текущую комнату.
var _search_until: Dictionary = {}
## Зона, которую тело сейчас обыскивает.
var _search_zone: Dictionary = {}
## Текущая точка обыска или сектора.
var _search_spot: Dictionary = {}
## Когда комнату последний раз закончили обыскивать.
var _zone_search_at: Dictionary = {}
## Зона клетки пола.
var _zones: Dictionary = {}
## Клетки коридоров.
var _hall_cells: Dictionary = {}
## Ось коридора в клетке.
var _hall_axis: Dictionary = {}
## AABB коридоров.
var _hall_boxes: Array = []
## Контроль состояний комнат.
var _rooms_ctl: RefCounted
## Отряды натиска по индексу коридора.
var _push: Dictionary = {}
## Угол обхода без жетона ближнего удара.
var _orbit_yaw: Dictionary = {}
## Направление обхода: плюс или минус один.
var _orbit_dir: Dictionary = {}
## Пауза смены направления обхода.
var _orbit_cool: Dictionary = {}
## Сколько тело ждало жетон ближнего удара.
var _melee_wait: Dictionary = {}
## Половина стороны помещения по span или маске.
var _world_half: float = 0.0
## Слух и last_known.
var _sense := Sense.new()


## Готовит учёт тел и слушает разрушение укрытий.
func _ready() -> void:
	add_to_group(&"tactics")
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.connect(&"cover_destroyed", Callable(self, &"_on_cover_destroyed"))
		if not bus.is_connected(&"shot_fired", Callable(self, &"_on_player_shot")):
			bus.connect(&"shot_fired", Callable(self, &"_on_player_shot"))


## По таймеру пересчитывает роли. Карта пути тикает каждый кадр у владельца.
func _process(delta: float) -> void:
	Predict.note(_player_node())
	_tick_nav(delta)
	_tick_sense(delta)
	_clock += delta
	if _clock < Config.TACTICS_TICK:
		return
	_clock = 0.0
	step()


## Принимает сетку помещения: где стены и ящики. В осаде span из layout, не квадрат арены.
func bind(layout: Dictionary) -> void:
	reset_roster()
	_sense.clear()
	_covers.clear()
	_low_covers.clear()
	_low_posts.clear()
	_flank.clear()
	_hold_goal.clear()
	_hold_at.clear()
	_search_until.clear()
	_search_zone.clear()
	_search_spot.clear()
	_zone_search_at.clear()
	_zones = layout.get("zone_of", { }) as Dictionary
	var radius := int(layout.get("radius", 12))
	var span := int(layout.get("span", 0))
	if span <= 0:
		span = int(ceil(Config.ARENA_HALF_EXTENT / Config.GRID_STEP))
	if span < radius:
		span = radius
	_shift = span
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(0, 0, span * 2 + 1, span * 2 + 1)
	_grid.cell_size = Vector2(Config.GRID_STEP, Config.GRID_STEP)
	_grid.offset = Vector2(-float(span) * Config.GRID_STEP, -float(span) * Config.GRID_STEP)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_AT_LEAST_ONE_WALKABLE
	_grid.update()
	var blocked: Dictionary = layout.get("blocked", { })
	for key: Variant in blocked.keys():
		if key is Vector2i:
			var raw: Vector2i = key
			_solid(_stored(raw))
	var mask: Dictionary = layout.get("mask", { })
	var cores: Dictionary = layout.get("cores", { })
	if not mask.is_empty():
		for z: int in range(-span, span + 1):
			for x: int in range(-span, span + 1):
				var raw := Vector2i(x, z)
				if not mask.has(raw) or cores.has(raw):
					_solid(_stored(raw))
	_grid.update()
	_nav = NavField.new()
	_nav.bind(span, _shift, mask, cores)
	_nav.apply_layout_walls(layout)
	_world_half = float(span) * Config.GRID_STEP
	if not mask.is_empty():
		for key: Variant in mask.keys():
			if key is Vector2i:
				var cell: Vector2i = key
				_world_half = maxf(_world_half, absf(float(cell.x)) * Config.GRID_STEP)
				_world_half = maxf(_world_half, absf(float(cell.y)) * Config.GRID_STEP)
	_opening_posts = _nav.opening_posts()
	_sense.rebuild_posts(
		_zones,
		Callable(self, &"_post_is_corner"),
		Callable(self, &"in_corridor"),
		Callable(self, &"_post_uncorner"),
		Callable(self, &"_post_in_cover"),
	)
	_fill_arena_posts()
	_nav_rebuilds = 0
	_hall_cells.clear()
	_hall_axis.clear()
	_hall_boxes.clear()
	_push.clear()
	_rooms_ctl = RoomControl.new()
	_rooms_ctl.bind_zones(_zones)
	var step := Config.GRID_STEP
	for hall: Dictionary in layout.get("corridors", []):
		var axis := StringName(hall.get("axis", &"x"))
		var dir := Vector3.RIGHT if axis == &"x" else Vector3.FORWARD
		var cells: Dictionary = hall.get("cells", { }) as Dictionary
		if cells.is_empty():
			continue
		var min_x := 99
		var max_x := -99
		var min_z := 99
		var max_z := -99
		for cell: Vector2i in cells.keys():
			_hall_cells[cell] = true
			_hall_axis[cell] = dir
			min_x = mini(min_x, cell.x)
			max_x = maxi(max_x, cell.x)
			min_z = mini(min_z, cell.y)
			max_z = maxi(max_z, cell.y)
		var minx := float(min_x) * step - step * 0.5
		var maxx := float(max_x) * step + step * 0.5
		var minz := float(min_z) * step - step * 0.5
		var maxz := float(max_z) * step + step * 0.5
		_hall_boxes.append(
			{
				"minx": minx,
				"maxx": maxx,
				"minz": minz,
				"maxz": maxz,
				"axis": dir,
				"a": int(hall.get("a", 0)),
				"b": int(hall.get("b", 1)),
			}
		)


## Считает карту после расстановки ящиков, до первого боевого кадра.
func warm_nav() -> void:
	if _nav == null:
		return
	var player := _player_node()
	var at := player.global_position if player != null else Vector3.ZERO
	_nav.force_rebuild(at)
	_nav_rebuilds = int(_nav.rebuilt)


## Кого считать игроком, если группа ещё не собрана.
func set_player(body: Node3D) -> void:
	_player = body


## Подменяет опасность перезарядки, нужно проверкам.
func set_danger(value: float) -> void:
	_danger_override = value


## Берёт врага на учёт. С дерева снимает tree_exiting, не ждёт prune.
func register_body(body: Variant) -> void:
	if not _ok(body) or not (body is Node) or _bodies.has(body):
		return
	var node := body as Node
	var kind := _kind(node)
	if str(kind).begins_with("boss_") or str(kind).begins_with("mini_"):
		return
	_bodies.append(node)
	_known[Steer.nid(node)] = true
	var cb := Callable(self, &"_on_body_exiting").bind(node)
	if not node.tree_exiting.is_connected(cb):
		node.tree_exiting.connect(cb, CONNECT_ONE_SHOT)


## Запоминает босса отдельно от рядовых.
func bind_boss(body: Node) -> void:
	_boss = body


## Забывает босса, когда тот умер.
func clear_boss(body: Node) -> void:
	if _boss == body:
		_boss = null


## Текущий босс или пусто.
func boss_body() -> Node:
	if _boss != null and not is_instance_valid(_boss):
		_boss = null
	return _boss


## Живые тела на учёте. Замершие и мёртвые не входят.
func living() -> Array:
	var out: Array = []
	for body: Variant in _bodies:
		if not _alive(body) or not (body is Node3D):
			continue
		if (
			body is CharacterBody3D
			and not (body as CharacterBody3D).is_physics_processing()
			and not (body as Node).has_meta(&"trace_id")
		):
			continue
		out.append(body)
	return out


## Сколько ссылок в списке учёта, включая мёртвых, пока не сняли.
func enrolled() -> int:
	return _bodies.size()


## Сдвигает назначенный угол слота. После удара боевик уходит с хвоста.
func shift_slot(body: Variant, delta: float) -> void:
	if not _ok(body):
		return
	var id := Steer.nid(body)
	var yaw := float(_slot_ang.get(id, 0.0)) + delta
	_slot_ang[id] = yaw


## Тела с этой меткой тактики.
func marked(kind: StringName) -> Array:
	var found: Array = []
	for body: Variant in _bodies:
		if body == null or not is_instance_valid(body):
			continue
		var node := body as Node
		if node != null and str(node.get(&"kind")) == str(kind):
			found.append(node)
	return found


## Снимает тело с учёта. Зовётся при смерти, detach и tree_exiting.
func unregister_body(body: Variant) -> void:
	if body == null:
		return
	_drop_push(body)
	_bodies.erase(body)
	if not _ok(body):
		return
	var id := Steer.nid(body)
	_known.erase(id)
	_rated.erase(id)
	_wish.erase(id)
	_melee.erase(id)
	_shots.erase(id)
	_paths.erase(id)
	_stamps.erase(id)
	_post_dirty.erase(id)
	_favored.erase(id)
	_slot_ang.erase(id)
	_fire_ang.erase(id)
	_fire_rad.erase(id)
	_hold_goal.erase(id)
	_hold_at.erase(id)
	_search_until.erase(id)
	_search_zone.erase(id)
	_search_spot.erase(id)
	_orbit_yaw.erase(id)
	_orbit_dir.erase(id)
	_orbit_cool.erase(id)
	_melee_wait.erase(id)
	_sense.forget(id)


## Тело выходит из дерева: free / queue_free / смена родителя.
## Живой после возвращения в дерево снова встаёт на учёт (tree_entered).
func _on_body_exiting(body: Variant) -> void:
	unregister_body(body)
	if not _ok(body) or not (body is Node):
		return
	var node := body as Node
	var back := Callable(self, &"_on_body_entered").bind(node)
	if not node.tree_entered.is_connected(back):
		node.tree_entered.connect(back, CONNECT_ONE_SHOT)


## Живой враг вернулся в дерево после смены родителя — снова на учёт.
func _on_body_entered(body: Variant) -> void:
	if _alive(body):
		register_body(body)


## Убирает тело из отрядов натиска.
func _drop_push(body: Variant) -> void:
	var drop: Array = []
	for hi: Variant in _push.keys():
		var pack: Dictionary = _push[hi]
		var kept: Array = []
		for item: Variant in pack.get("ids", []):
			if item == body or not _ok(item):
				continue
			kept.append(item)
		if kept.is_empty():
			drop.append(hi)
		else:
			pack["ids"] = kept
	for hi: Variant in drop:
		_push.erase(hi)


## Берёт укрытие как твёрдую клетку.
func register_cover(cover: Node3D) -> void:
	if cover == null or _covers.has(cover):
		return
	_covers.append(cover)
	_note_low_cover(cover)
	if _grid == null:
		return
	var cell := _cell(cover.global_position)
	if _inside(cell):
		_grid.set_point_solid(cell, true)
		_grid.update()
	if _nav != null:
		_nav.mark_world(cover.global_position, true)


## Убирает укрытие из учёта.
func unregister_cover(cover: Node) -> void:
	if cover == null:
		return
	_covers.erase(cover)
	_low_covers.erase(cover)
	rebuild_low_posts()
	if cover is Node3D:
		cover_gone((cover as Node3D).global_position)


## Длительность последнего step в миллисекундах.
var last_tick_ms: float = 0.0
## Сколько раз поле пересчитали за последний step.
var last_paths: int = 0
## Разбивка времени последнего step по частям.
var last_parts: Dictionary = {}


## Личный A* не строится: направление читают из карты.
func _refresh_paths() -> void:
	pass


## Пересчитывает, кто давит, кто стреляет и куда кому идти.
func step() -> void:
	var started := Time.get_ticks_usec()
	var paths_before := paths_built
	if not is_processing():
		_tick_nav(Config.NAV_FLOW_TICK)
	_spin += Config.TACTICS_TICK * 0.8
	_observe()
	_prune()
	_tick_rooms()
	_tick_push()
	var mark := Time.get_ticks_usec()
	var prune_ms := float(mark - started) / 1000.0
	var player := _player_node()
	if player == null:
		last_paths = 0
		last_tick_ms = prune_ms
		last_parts = { "prune": prune_ms }
		return
	var origin := player.global_position
	_sense.pick_hunters(_bodies, Callable(self, &"_kind"))
	_mark_flank(origin)
	_assign_slots(player)
	var slots_ms := float(Time.get_ticks_usec() - mark) / 1000.0
	mark = Time.get_ticks_usec()
	_assign_fire(player)
	var fire_ms := float(Time.get_ticks_usec() - mark) / 1000.0
	mark = Time.get_ticks_usec()
	var cap := _token_cap(true)
	if _danger() >= Config.RELOAD_LONG_DANGER:
		cap += int(Config.TACTIC_REACT[&"reload"][&"melee_extra"])
	_melee.clear()
	_shots.clear()
	_favored.clear()
	_mark_pairs()
	var melee_list: Array = []
	var shot_list: Array = []
	for body: Variant in _bodies:
		if not _alive(body):
			continue
		var role := _role(body)
		var holding_line := _kind(body) == &"shield" and _nearest_of(body, &"shooter") != null
		if (role == &"pressure" or role == &"tank" or _kind(body) == &"elite") and not holding_line:
			melee_list.append(body)
		if role == &"fire" or role == &"grenade" or _kind(body) == &"shield":
			shot_list.append(body)
	var melee_order := _by_distance(melee_list, origin, false)
	var shot_order := _by_distance(shot_list, origin, _flag(&"sniper"))
	_assign_melee(melee_order, cap)
	_advance_orbit()
	var shots := 0
	for body: Variant in shot_order:
		if shots >= _token_cap(false):
			break
		if _kind(body) == &"grenadier":
			if not _grenade_sees(body, origin):
				continue
		elif not _sees(body, origin):
			continue
		_shots[Steer.nid(body)] = true
		shots += 1
	var slot := 0
	var total := maxi(_bodies.size(), 1)
	for body: Variant in _bodies:
		if not _alive(body):
			continue
		var id: int = Steer.nid(body)
		_wish[id] = _wish_for(body, origin, slot, total, player)
		_rated[id] = true
		slot += 1
	var token_ms := float(Time.get_ticks_usec() - mark) / 1000.0
	mark = Time.get_ticks_usec()
	_apply_pairs(origin)
	_refresh_paths()
	var path_ms := float(Time.get_ticks_usec() - mark) / 1000.0
	var rebuilt := 0
	if _nav != null:
		rebuilt = int(_nav.rebuilt) - _nav_rebuilds
		_nav_rebuilds = int(_nav.rebuilt)
	last_paths = rebuilt
	last_tick_ms = float(Time.get_ticks_usec() - started) / 1000.0
	last_parts = {
		"prune": prune_ms,
		"slots": slots_ms,
		"fire": fire_ms,
		"tokens": token_ms,
		"paths": path_ms,
		"nav": float(_nav.last_ms) if _nav != null else 0.0,
	}


## Точка, куда это тело должно идти.
func goal(body: Variant) -> Variant:
	if not _alive_spatial(body):
		return null
	var id: int = Steer.nid(body)
	if not _wish.has(id):
		return null
	var kind := _kind(body)
	var role := _role(body)
	var spot := (body as Node3D).global_position
	var player := _player_node()
	if _night_lost(body, player):
		var last := _hunt_origin(body, player)
		if _nav != null:
			return _nav.step_to(spot, last)
		return last
	if (
		player != null
		and (role == &"fire" or role == &"grenade" or role == &"support")
		and _in_hall_or_gap(spot)
	):
		var hunt := (player as Node3D).global_position
		## Пост только в комнате игрока. В щели у плиты двери — ось, иначе кольцо тянет в косяк.
		if (
			not in_corridor(spot)
			and same_room(body, player)
			and spot.distance_to(hunt) <= Config.SHOOTER_POST_MIN + Config.GRID_STEP
		):
			return _fire_ring(body, hunt)
		return hall_goal(body as Node3D, hunt)
	if player != null and _on_hall_duty(body as Node3D, _anchor(body, player)):
		return hall_goal(body as Node3D, _anchor(body, player))
	if _in_push(body) and player != null and not same_room(body, player):
		return hall_goal(body as Node3D, (player as Node3D).global_position)
	var zone := _zone_at(spot)
	if _rooms_ctl != null and zone >= 0 and not in_corridor(spot):
		var rst := _rooms_ctl.state_of(zone) as StringName
		if rst == Config.ROOM_ST_CONSOLIDATE and not _in_push(body):
			return _door_post(body, zone)
		if rst == Config.ROOM_ST_HOSTILE:
			var fighting := false
			if player != null:
				fighting = same_room(body, player) and not Steer.rush_mode(
					body as Node3D, player as Node3D
				)
			if not fighting:
				return _memory_goal(body, spot, player)
	if not _sense.ready(id) and not _mem_los(body, player):
		if in_corridor(spot) and player != null:
			return hall_goal(body as Node3D, (player as Node3D).global_position)
		return _zone_patrol(body, spot)
	if (
		player != null
		and (role == &"fire" or role == &"grenade" or role == &"support")
		and not same_room(body, player)
	):
		if in_corridor(spot):
			return hall_goal(body as Node3D, _anchor(body, player))
		return _memory_goal(body, spot, player)
	var wish := _snap_floor(_wish[id], kind)
	if role == &"fire" or role == &"grenade":
		wish = _keep_goal(id, wish, body)
	if role == &"fire" or role == &"grenade" or role == &"support":
		if has_zones() and _nav != null and spot.distance_to(wish) > Config.GRID_STEP * 0.5:
			if not _line_open(spot, wish):
				return _nav.step_to(spot, wish)
		return wish
	## Собака на кольце слота; к игроку её ведёт act_swarm при укусе, не goal.
	if (
		kind == &"swarm"
		and player != null
		and not Steer.rush_mode(body as Node3D, player as Node3D)
	):
		wish = _swarm_ring(wish, (player as Node3D).global_position, body)
	if (
		player != null
		and Steer.rush_mode(body as Node3D, player as Node3D)
		and not Steer.slot_ok(body as Node3D, player as Node3D)
	):
		if in_corridor(spot) and _nav != null:
			return project_hall(_nav.step_to(spot, (player as Node3D).global_position))
		if same_room(body, player):
			var hunt := _anchor(body, player)
			if _nav != null and not _line_open(spot, hunt):
				return _flow_goal(body, spot)
			if _melee.has(id):
				return hunt
			return _approach_spread(body, hunt)
		return _memory_goal(body, spot, player)
	var origin := _anchor(body, player) if player != null else wish
	var gap := spot.distance_to(origin)
	if role == &"pressure":
		if kind == &"swarm":
			return wish
		if player != null and same_room(body, player):
			var hunt := _anchor(body, player)
			if _nav != null and not _line_open(spot, hunt):
				return _flow_goal(body, spot)
			if _melee.has(id) or not Steer.slot_ok(body as Node3D, player as Node3D):
				return hunt
		if gap <= Config.NAV_FAR:
			var strike := wish
			if _nav != null and not _line_open(spot, strike):
				return _flow_goal(body, spot)
			return strike
		if _nav == null:
			return wish
		return _flow_goal(body, spot)
	if role == &"tank":
		if _nav != null and spot.distance_to(wish) > Config.GRID_STEP * 0.5:
			if not _line_open(spot, wish):
				return _nav.step_to(spot, wish)
		return wish
	if _nav == null:
		if _grid == null or _line_open(spot, wish):
			return wish
		var found: PackedVector2Array = _paths.get(id, PackedVector2Array())
		if found.size() < 2:
			return wish
		return _waypoint(body as Node3D, found)
	return _flow_goal(body, spot)


## Пост держит SHOOTER_HOLD, пока нет урона, потери взгляда или слома укрытия.
func _keep_goal(id: int, wish: Vector3, body: Node = null) -> Vector3:
	var now := Time.get_ticks_msec()
	if not _hold_goal.has(id):
		_hold_goal[id] = wish
		_hold_at[id] = now
		return wish
	var old: Vector3 = _hold_goal[id]
	var force := _post_dirty.has(id)
	if body != null and bool(body.get_meta(&"ai_hurt", false)):
		force = true
	var player := _player_node()
	if (
		not force
		and body is Node3D
		and player != null
		and not Steer.sees_from(body as Node3D, old, player.global_position)
	):
		force = true
	var age := now - int(_hold_at.get(id, 0))
	if not force and age < int(Config.SHOOTER_HOLD * 1000.0):
		return old
	if not force and old.distance_to(wish) < Config.NAV_GOAL_GAIN:
		return old
	_hold_goal[id] = wish
	_hold_at[id] = now
	return wish


## Слот и пост только на свободной клетке, не ближе радиус + POST_WALL_PAD к стене, не в углу.
func _snap_floor(at: Vector3, kind: StringName) -> Vector3:
	var pad := Config.body_radius(kind) + Config.POST_WALL_PAD
	var held := Steer.inside(at, pad)
	if _nav == null:
		return held
	var open: Vector3 = _nav.snap_open(held)
	if _nav.has_method(&"clear_wall"):
		open = _nav.clear_wall(open, pad)
	return _open_post(open, kind)


## Выдать ли жетон ближнего удара.
func allow_melee(body: Variant) -> bool:
	if not _alive(body) or not (body is Node3D):
		return false
	if in_corridor((body as Node3D).global_position):
		var hunter := _player_node()
		if hunter != null and same_room(body, hunter):
			pass
		elif hunter == null or not in_corridor(hunter.global_position):
			return false
		var reach := 1.6
		if "melee_range" in body:
			reach = float(body.get(&"melee_range"))
		return (
			(body as Node3D).global_position.distance_to(hunter.global_position) <= reach * 1.35
		)
	var id: int = Steer.nid(body)
	if not _known.has(id) or not _rated.has(id):
		return true
	var role := _role(body)
	if role != &"pressure" and role != &"tank" and _kind(body) != &"elite":
		return false
	return _melee.has(id)


## Выдать ли жетон выстрела.
func allow_shot(body: Variant) -> bool:
	if not _alive(body) or not (body is Node3D):
		return false
	if in_corridor((body as Node3D).global_position):
		return false
	var id: int = Steer.nid(body)
	if not _known.has(id) or not _rated.has(id):
		return true
	var role := _role(body)
	if role != &"fire" and role != &"grenade" and _kind(body) != &"shield":
		return false
	if not _shots.has(id):
		return false
	var player := _player_node()
	if player == null:
		return false
	if role == &"grenade":
		return _grenade_sees(body, player.global_position)
	if not _alive(body) or not (body is Node3D):
		return false
	return Steer.sees(body as Node3D, player.global_position)


## Какой удар роли сейчас разрешён.
func strike(_body: Node) -> Variant:
	var player := _player_node()
	if player == null:
		return null
	var cover := _nearest_cover(player.global_position)
	if cover == null:
		return null
	var gap := cover.global_position.distance_to(player.global_position)
	if _flag(&"cover") or gap <= 8.0:
		return cover.global_position
	return null


## Какое укрытие это тело должно ломать или занимать.
func focus_cover(_body: Node) -> Node:
	var player := _player_node()
	if player == null:
		return null
	return _nearest_cover(player.global_position)


## Напарник пары щит-стрелок.
func partner(body: Variant) -> Node:
	if not _ok(body):
		return null
	if _kind(body) != &"medic":
		return null
	var heavy := _nearest_of(body, &"heavy")
	if heavy != null:
		return heavy
	return _nearest_of(body, &"elite")


## Тело выстрелило, жетон можно отдать другому.
func note_shot(body: Variant) -> void:
	if not _ok(body):
		return
	var role := _role(body)
	if role != &"fire" and role != &"grenade":
		return
	_post_dirty[Steer.nid(body)] = true


## Тело попало.
func note_hit(body: Variant) -> void:
	note_shot(body)


## Клетки пути этого тела в обход ящиков.
func path_of(body: Variant) -> PackedVector2Array:
	if not _ok(body):
		return PackedVector2Array()
	var found: PackedVector2Array = _paths.get(Steer.nid(body), PackedVector2Array())
	var raw := PackedVector2Array()
	for point: Vector2 in found:
		raw.append(Vector2(point.x - float(_shift), point.y - float(_shift)))
	return raw


## Сколько раз путь этого тела уже пересчитывали.
func path_stamp(body: Node) -> int:
	return int(_stamps.get(Steer.nid(body), 0))


## Просит пересчитать путь на следующем шаге.
func repath(_body: Node) -> void:
	if _nav != null:
		_nav.note_cover_change()


## Клетка стала твёрдой.
func block_at(place: Vector3) -> void:
	if _grid == null:
		return
	var cell := _cell(place)
	if not _inside(cell):
		return
	_grid.set_point_solid(cell, true)
	_grid.update()
	if _nav != null:
		_nav.mark_world(place, true)


## Укрытие сломано, клетка снова проходима.
func cover_gone(place: Vector3) -> void:
	if _grid == null:
		return
	var cell := _cell(place)
	if not _inside(cell):
		return
	_grid.set_point_solid(cell, false)
	_grid.update()
	if _nav != null:
		_nav.mark_world(place, false)
		_refresh_openings_near(place)
	_dirty_posts_near(place)


## Слушает сигнал сломанного укрытия.
func _on_cover_destroyed(place: Vector3) -> void:
	cover_gone(place)
	_try_break_skip()


## Дальние у сломанного укрытия сразу ищут новый пост.
func _dirty_posts_near(place: Vector3) -> void:
	for body: Variant in _bodies:
		if not _alive_spatial(body):
			continue
		var role := _role(body)
		if role != &"fire" and role != &"grenade":
			continue
		if (body as Node3D).global_position.distance_to(place) > 10.0:
			continue
		var id := Steer.nid(body)
		_post_dirty[id] = true
		_hold_goal.erase(id)
		_hold_at.erase(id)


## Поле расстояний этой тактики.
func nav_field() -> RefCounted:
	return _nav


## Просвет клетки в точке мира. Без поля — запасное широкое значение.
func passage_at(world: Vector3) -> float:
	if _nav == null:
		return 8.0
	return float(_nav.passage_at(world))


## Граница помещения по маске или span штампа. Квадрат ARENA_HALF_EXTENT — только если маски нет.
func clamp_world(at: Vector3, pad: float) -> Vector3:
	var h := Config.ARENA_HALF_EXTENT - pad
	if _world_half > 0.0:
		h = maxf(h, _world_half - pad)
	return Vector3(clampf(at.x, -h, h), at.y, clampf(at.z, -h, h))


## Тело внутри AABB прямого коридора (отрезка), не полосы и не колонны.
func in_corridor(world: Vector3) -> bool:
	return not _box_at(world).is_empty()


## Клетка без зоны — коридор только если есть AABB залов. Открытая арена не зал.
func _in_hall_or_gap(world: Vector3) -> bool:
	if in_corridor(world):
		return true
	if _hall_boxes.is_empty():
		return false
	return _zone_at(world) < 0


## Ось коридора в этой точке. Вне коридора — нуль.
func corridor_axis(world: Vector3) -> Vector3:
	var box := _box_at(world)
	if box.is_empty():
		return Vector3.ZERO
	var raw: Variant = box.get("axis", Vector3.ZERO)
	if raw is Vector3:
		return (raw as Vector3).normalized()
	return Vector3.ZERO


## Точка на центральной оси того AABB, где стоит world.
func project_hall(world: Vector3) -> Vector3:
	var box := _box_at(world)
	if box.is_empty():
		return world
	var axis: Vector3 = box.get("axis", Vector3.RIGHT)
	axis.y = 0.0
	if axis.length_squared() < 0.01:
		axis = Vector3.RIGHT
	else:
		axis = axis.normalized()
	var mid := _axis_point(box, 0.5)
	mid.y = world.y
	var at := mid + axis * (world - mid).dot(axis)
	at.y = world.y
	return at


## Идти по оси; если коридор занят — ждать у входа со своей стороны.
func hall_goal(body: Variant, hunt: Vector3) -> Vector3:
	var spot := hunt
	if _ok(body) and body is Node3D:
		spot = (body as Node3D).global_position
	var box := _box_at(spot)
	if box.is_empty():
		box = _box_between(spot, hunt)
	if box.is_empty():
		return hunt
	## Сначала рот / внутрь своего коридора, не живая клетка игрока сквозь стены.
	if not _point_in_box(box, spot):
		if _count_in_box(box) >= Config.CORRIDOR_CAP:
			return _mouth(box, spot)
		var mouth := _mouth(box, spot)
		mouth.y = spot.y
		var gap := Vector3(mouth.x - spot.x, 0.0, mouth.z - spot.z)
		if gap.length_squared() > 0.36:
			return mouth
		var inside := _hall_enter(box, spot)
		inside.y = spot.y
		return inside
	return _next_on_axis(spot, hunt, box)


## Тело в коридоре или коридор на пути к цели уже заполнен.
func _on_hall_duty(body: Variant, hunt: Vector3) -> bool:
	if not _ok(body) or not (body is Node3D):
		return false
	var spatial := body as Node3D
	var here := _zone_at(spatial.global_position)
	var there := _zone_at(hunt)
	if here >= 0 and here == there:
		return false
	if in_corridor(spatial.global_position):
		return true
	var box := _box_between(spatial.global_position, hunt)
	if box.is_empty():
		return false
	return _count_in_box(box) >= Config.CORRIDOR_CAP


## AABB коридора, в котором лежит точка. Пусто, если точка не в коридоре.
func _box_at(world: Vector3) -> Dictionary:
	for box: Dictionary in _hall_boxes:
		if _point_in_box(box, world):
			return box
	return { }


## Коридор у точки from (откуда идём), иначе ближайший по сумме расстояний до from и to.
func _box_between(from: Vector3, to: Vector3) -> Dictionary:
	var hit := _box_at(from)
	if not hit.is_empty():
		return hit
	var from_z := _zone_at(from)
	var to_z := _zone_at(to)
	var nxt := _next_zone(from_z, to_z)
	if nxt >= 0:
		var hop := _hall_ab(from_z, nxt)
		if not hop.is_empty():
			return hop
	var best := { }
	var best_d := 1.0e9
	for box: Dictionary in _hall_boxes:
		var mid := _axis_point(box, 0.5)
		var d := from.distance_squared_to(mid) + to.distance_squared_to(mid)
		if d < best_d:
			best_d = d
			best = box
	return best


## Следующая комната по графу коридоров к цели. Не живая клетка.
func _next_zone(from_z: int, to_z: int) -> int:
	if from_z < 0 or from_z == to_z:
		return -1
	if to_z < 0:
		var hunter := _player_node()
		if hunter == null:
			return -1
		var hb := _box_at(hunter.global_position)
		if hb.is_empty():
			return -1
		var ha := int(hb.get("a", -1))
		var hb2 := int(hb.get("b", -1))
		if ha == from_z:
			return hb2
		if hb2 == from_z:
			return ha
		var hop_a := _next_zone(from_z, ha)
		if hop_a >= 0:
			return hop_a
		return _next_zone(from_z, hb2)
	var prev: Dictionary = {}
	prev[from_z] = -1
	var q: Array[int] = [from_z]
	var qi := 0
	while qi < q.size():
		var z := q[qi]
		qi += 1
		if z == to_z:
			break
		for box: Dictionary in _hall_boxes:
			var a := int(box.get("a", -1))
			var b := int(box.get("b", -1))
			var hop := -1
			if a == z:
				hop = b
			elif b == z:
				hop = a
			if hop < 0 or prev.has(hop):
				continue
			prev[hop] = z
			q.append(hop)
	if not prev.has(to_z):
		return -1
	var cur := to_z
	while int(prev[cur]) != from_z and int(prev[cur]) >= 0:
		cur = int(prev[cur])
	return cur


## AABB коридора между двумя зонами графа.
func _hall_ab(a: int, b: int) -> Dictionary:
	for box: Dictionary in _hall_boxes:
		var xa := int(box.get("a", -1))
		var xb := int(box.get("b", -1))
		if (xa == a and xb == b) or (xa == b and xb == a):
			return box
	return { }


## Точка внутри AABB коридора по X и Z.
func _point_in_box(box: Dictionary, world: Vector3) -> bool:
	return (
		world.x >= float(box["minx"])
		and world.x <= float(box["maxx"])
		and world.z >= float(box["minz"])
		and world.z <= float(box["maxz"])
	)


## Сколько живых тел стоит в этом коридоре.
func _count_in_box(box: Dictionary) -> int:
	var n := 0
	for item: Variant in _bodies:
		if not _alive(item) or not (item is Node3D):
			continue
		var at := (item as Node3D).global_position
		if not _point_in_box(box, at):
			continue
		var t := _axis_t(box, at)
		if t < 0.18 or t > 0.82:
			continue
		n += 1
	return n


## Доля вдоль оси коридора: 0 — один конец, 1 — другой.
func _axis_t(box: Dictionary, world: Vector3) -> float:
	var a := _axis_point(box, 0.0)
	var b := _axis_point(box, 1.0)
	var span := b - a
	span.y = 0.0
	var d := span.length_squared()
	if d < 0.01:
		return 0.5
	var w := world - a
	w.y = 0.0
	return clampf(w.dot(span) / d, 0.0, 1.0)


## Точка на оси коридора: t ноль — один конец, единица — другой.
func _axis_point(box: Dictionary, t: float) -> Vector3:
	var axis: Vector3 = box.get("axis", Vector3.RIGHT)
	if absf(axis.x) > absf(axis.z):
		var x := lerpf(float(box["minx"]), float(box["maxx"]), t)
		var z := (float(box["minz"]) + float(box["maxz"])) * 0.5
		return Vector3(x, 0.0, z)
	var z2 := lerpf(float(box["minz"]), float(box["maxz"]), t)
	var x2 := (float(box["minx"]) + float(box["maxx"])) * 0.5
	return Vector3(x2, 0.0, z2)


## Точка на оси сразу за своим ртом: вход в коридор, не стойка у косяка.
func _hall_enter(box: Dictionary, from: Vector3) -> Vector3:
	var a := _axis_point(box, 0.0)
	a.y = from.y
	var b := _axis_point(box, 1.0)
	b.y = from.y
	var t := 0.22 if from.distance_squared_to(a) <= from.distance_squared_to(b) else 0.78
	var inside := _axis_point(box, t)
	inside.y = from.y
	return inside


## Точка ожидания снаружи ближайшего конца коридора.
func _mouth(box: Dictionary, from: Vector3) -> Vector3:
	var a := _axis_point(box, 0.0)
	var b := _axis_point(box, 1.0)
	var axis: Vector3 = box.get("axis", Vector3.RIGHT)
	axis.y = 0.0
	if axis.length_squared() < 0.01:
		axis = Vector3.RIGHT
	else:
		axis = axis.normalized()
	var use_a := from.distance_squared_to(a) <= from.distance_squared_to(b)
	var mouth := a if use_a else b
	var out := -axis if use_a else axis
	return mouth + out * 0.45


## Шаг из AABB коридора в комнату охоты: клетка проёма / поле, не луч сквозь плиту двери.
func _hall_into_room(box: Dictionary, hunt: Vector3, from: Vector3) -> Vector3:
	if _nav != null:
		var hop: Vector3 = _nav.step_to(from, hunt)
		hop.y = from.y
		if hop.distance_squared_to(from) > Config.AIM_RAY_EPSILON:
			return hop
	var pz := _zone_at(hunt)
	var mouth := _mouth(box, hunt)
	mouth.y = from.y
	var best := mouth
	var best_d := 1.0e9
	for post: Vector3 in _opening_posts:
		if in_corridor(post):
			continue
		if pz >= 0 and _zone_at(post) != pz:
			continue
		var d := mouth.distance_squared_to(post)
		if d < best_d:
			best_d = d
			best = post
	if best_d < 1.0e9:
		best.y = from.y
		return best
	var out := hunt - mouth
	out.y = 0.0
	if out.length_squared() < Config.AIM_RAY_EPSILON:
		return hunt
	var leave := mouth + out.normalized() * (Config.WALL_THICKNESS + Config.ENEMY_RADIUS)
	var guard := 0
	while _point_in_box(box, leave) and guard < 8:
		leave += out.normalized() * Config.GRID_STEP
		guard += 1
	leave.y = from.y
	return leave


## Следующая точка вдоль оси коридора к цели. За краем AABB — вход в комнату охоты.
func _next_on_axis(from: Vector3, hunt: Vector3, box: Dictionary) -> Vector3:
	var axis: Vector3 = box.get("axis", Vector3.RIGHT)
	axis.y = 0.0
	if axis.length_squared() < 0.01:
		axis = Vector3.RIGHT
	else:
		axis = axis.normalized()
	var mid := _axis_point(box, 0.5)
	mid.y = from.y
	var along := (from - mid).dot(axis)
	var at := mid + axis * along
	var to_hunt := hunt - at
	to_hunt.y = 0.0
	var sign := 1.0 if to_hunt.dot(axis) >= 0.0 else -1.0
	var nxt := at + axis * sign * Config.GRID_STEP
	if not _point_in_box(box, nxt):
		## За плиту двери и за AABB: 1.25 м от рта часто всё ещё hall=true.
		return _hall_into_room(box, hunt, from)
	nxt.y = from.y
	return nxt


## Клетка сетки под точкой мира, без сдвига tactics_grid.
func _zone_cell(world: Vector3) -> Vector2i:
	return Vector2i(
		int(round(world.x / Config.GRID_STEP)),
		int(round(world.z / Config.GRID_STEP)),
	)


## Одна комната по зоне графа. Коридор (зона < 0) — не «та же комната», что и помещение.
func same_room(a: Variant, b: Variant) -> bool:
	if not _ok(a) or not _ok(b) or not (a is Node3D) or not (b is Node3D):
		return true
	if _zones.is_empty():
		return true
	var za := _zone_at((a as Node3D).global_position)
	var zb := _zone_at((b as Node3D).global_position)
	if za < 0 or zb < 0:
		return false
	return za == zb


## У раскладки есть зоны комнат.
func has_zones() -> bool:
	return not _zones.is_empty()


## Комнаты, где враг знает живую точку игрока: его комната и смежные по одному коридору.
func _intel_rooms(player: Node) -> Dictionary:
	var out: Dictionary = {}
	if player == null or not (player is Node3D) or not has_zones():
		return out
	var spot := (player as Node3D).global_position
	var pz := _zone_at(spot)
	var pbox := _box_at(spot)
	if pz >= 0:
		out[pz] = true
		for n: int in _neighbor_zones(pz):
			out[n] = true
	elif not pbox.is_empty():
		out[int(pbox.get("a", -1))] = true
		out[int(pbox.get("b", -1))] = true
	return out


## Коридоры зоны знания: при игроке в зале — только этот AABB, иначе рёбра его комнаты.
func _intel_halls(player: Node) -> Array:
	var halls: Array = []
	if player == null or not (player is Node3D) or not has_zones():
		return halls
	var spot := (player as Node3D).global_position
	var pz := _zone_at(spot)
	var pbox := _box_at(spot)
	if not pbox.is_empty() and pz < 0:
		halls.append(pbox)
		return halls
	for box: Dictionary in _hall_boxes:
		if int(box.get("a", -1)) == pz or int(box.get("b", -1)) == pz:
			halls.append(box)
	return halls


## Соседние зоны по одному ребру графа коридоров.
func _neighbor_zones(z: int) -> Array[int]:
	var out: Array[int] = []
	if z < 0:
		return out
	for box: Dictionary in _hall_boxes:
		var a := int(box.get("a", -1))
		var b := int(box.get("b", -1))
		var hop := -1
		if a == z:
			hop = b
		elif b == z:
			hop = a
		if hop < 0 or out.has(hop):
			continue
		out.append(hop)
	return out


## Два AABB одного коридора.
func _same_hall_box(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	return (
		is_equal_approx(float(a.get("minx", 0.0)), float(b.get("minx", 0.0)))
		and is_equal_approx(float(a.get("maxx", 0.0)), float(b.get("maxx", 0.0)))
		and is_equal_approx(float(a.get("minz", 0.0)), float(b.get("minz", 0.0)))
		and is_equal_approx(float(a.get("maxz", 0.0)), float(b.get("maxz", 0.0)))
	)


## Знает позицию по смежности комнат. Не взгляд и не запускает сигнал. Без графа — нет.
func _knows_by_zone(body: Variant, player: Node) -> bool:
	if not has_zones() or not _alive_spatial(body) or player == null:
		return false
	var spot := (body as Node3D).global_position
	var rooms := _intel_rooms(player)
	var ez := _zone_at(spot)
	if ez >= 0:
		return bool(rooms.get(ez, false))
	var box := _box_at(spot)
	if box.is_empty():
		return false
	for hall: Variant in _intel_halls(player):
		if _same_hall_box(hall as Dictionary, box):
			return true
	return false


## Состояние зоны. Без контроллера — HOSTILE.
func room_state(zone: int) -> StringName:
	if _rooms_ctl == null:
		return Config.ROOM_ST_HOSTILE
	return _rooms_ctl.state_of(zone)


## Словарь состояний всех зон.
func room_states() -> Dictionary:
	if _rooms_ctl == null:
		return {}
	return _rooms_ctl.states()


## Сколько тел сейчас в отрядах натиска.
func push_squad_n() -> int:
	var n := 0
	for pack: Variant in _push.values():
		n += (pack.get("ids", []) as Array).size()
	return n


## Считает живых по зонам и двигает состояния комнат.
func _tick_rooms() -> void:
	if _rooms_ctl == null:
		return
	var player := _player_node()
	var pz := _zone_at(player.global_position) if player != null else -1
	var alive: Dictionary = {}
	for item: Variant in _bodies:
		if not _alive_spatial(item):
			continue
		if in_corridor((item as Node3D).global_position):
			continue
		var z := _zone_at((item as Node3D).global_position)
		if z < 0:
			continue
		alive[z] = int(alive.get(z, 0)) + 1
	_rooms_ctl.tick(pz, alive, Config.TACTICS_TICK)


## Собирает отряд натиска из соседней комнаты в комнату игрока, если коридор свободен.
func _tick_push() -> void:
	_prune_push()
	if _rooms_ctl == null:
		return
	var pz: int = int(_rooms_ctl.player_room())
	if pz < 0:
		return
	for hi: int in _hall_boxes.size():
		if _push.has(hi):
			continue
		var box: Dictionary = _hall_boxes[hi]
		var a := int(box.get("a", -1))
		var b := int(box.get("b", -1))
		var from_z := -1
		var to_z := -1
		if pz == a:
			from_z = b
			to_z = a
		elif pz == b:
			from_z = a
			to_z = b
		else:
			continue
		var st := _rooms_ctl.state_of(from_z) as StringName
		var go := st == Config.ROOM_ST_CONTESTED
		if st == Config.ROOM_ST_CONSOLIDATE:
			go = bool(_rooms_ctl.ready_to_advance(from_z))
		if not go:
			continue
		if _push_hall_busy(box, hi):
			continue
		var squad := _pick_push(from_z)
		if squad.is_empty():
			continue
		_push[hi] = {"ids": squad, "from": from_z, "to": to_z}


## Снимает отряд, если все мертвы или все уже в целевой комнате и коридор пуст.
func _prune_push() -> void:
	var drop: Array = []
	for hi: Variant in _push.keys():
		var pack: Dictionary = _push[hi]
		var kept: Array = []
		var in_hall := 0
		var in_to := 0
		var to_z := int(pack.get("to", -1))
		for item: Variant in pack.get("ids", []):
			if not _alive_spatial(item):
				continue
			kept.append(item)
			if in_corridor((item as Node3D).global_position):
				in_hall += 1
			elif _zone_at((item as Node3D).global_position) == to_z:
				in_to += 1
		if kept.is_empty() or (in_hall == 0 and in_to == kept.size()):
			drop.append(hi)
		else:
			pack["ids"] = kept
	for hi: Variant in drop:
		_push.erase(hi)


## В этом коридоре уже идут тела другого отряда натиска.
func _push_hall_busy(box: Dictionary, self_hi: int) -> bool:
	for hi: Variant in _push.keys():
		if int(hi) == self_hi:
			continue
		var pack: Dictionary = _push[hi]
		for item: Variant in pack.get("ids", []):
			if not _alive_spatial(item):
				continue
			if _point_in_box(box, (item as Node3D).global_position):
				return true
	return false


## Набирает отряд из комнаты: чередует ближних и дальних, не больше PUSH_SQUAD_N.
func _pick_push(from_z: int) -> Array:
	var melee: Array = []
	var ranged: Array = []
	for item: Variant in _bodies:
		if not _alive_spatial(item):
			continue
		if in_corridor((item as Node3D).global_position):
			continue
		if _zone_at((item as Node3D).global_position) != from_z:
			continue
		if _in_push(item):
			continue
		if Steer.is_ranged(item):
			ranged.append(item)
		else:
			melee.append(item)
	var out: Array = []
	var i := 0
	var j := 0
	while out.size() < Config.PUSH_SQUAD_N and (i < melee.size() or j < ranged.size()):
		if i < melee.size() and (out.size() % 2 == 0 or j >= ranged.size()):
			out.append(melee[i])
			i += 1
		elif j < ranged.size():
			out.append(ranged[j])
			j += 1
		else:
			out.append(melee[i])
			i += 1
	return out


## Тело входит в какой-либо отряд натиска.
func _in_push(body: Node) -> bool:
	if body == null or not is_instance_valid(body):
		return false
	var id := Steer.nid(body)
	for pack: Variant in _push.values():
		for item: Variant in pack.get("ids", []):
			if item == null or not is_instance_valid(item):
				continue
			if item == body:
				return true
			if item is Object and Steer.nid(item) == id:
				return true
	return false


## Пост у проёма комнаты. Если комната смотрит в другую, ближе к устью того коридора.
func _door_post(body: Node, zone: int) -> Vector3:
	var here := (body as Node3D).global_position
	var look := -1
	var player := _player_node()
	if player != null:
		look = _next_zone(zone, _zone_at(player.global_position))
	if look < 0 and _rooms_ctl != null:
		look = int(_rooms_ctl.look_of(zone))
	var box := { }
	if look >= 0:
		box = _hall_ab(zone, look)
	if box.is_empty():
		var hunt := here
		if player != null:
			hunt = player.global_position
		var best_d := 1.0e9
		for item: Dictionary in _hall_boxes:
			var a := int(item.get("a", -1))
			var b := int(item.get("b", -1))
			if a != zone and b != zone:
				continue
			var d := hunt.distance_squared_to(_mouth(item, hunt))
			if d < best_d:
				best_d = d
				box = item
	if box.is_empty():
		return here
	## Рот коридора со стороны комнаты. Внутрь — hall_goal и CAP.
	var mouth := _mouth(box, here)
	mouth.y = here.y
	return mouth


## Пост проёма зоны по остатку nid. Если постов нет — шаг поля к игроку.
func _patrol_post(body: Node, zone: int) -> Vector3:
	var posts: Array[Vector3] = []
	for post: Vector3 in _opening_posts:
		if _zone_at(post) == zone:
			posts.append(post)
	if posts.is_empty():
		var player := _player_node()
		if player != null and _nav != null:
			return _flow_goal(body, (body as Node3D).global_position)
		return (body as Node3D).global_position
	var pick := Steer.nid(body) % posts.size()
	return _open_post(_snap_floor(posts[pick], _kind(body)), _kind(body))


## Зона комнаты в точке. Коридор и неизвестная клетка дают минус один.
func _zone_at(world: Vector3) -> int:
	var cell := Vector2i(
		int(round(world.x / Config.GRID_STEP)),
		int(round(world.z / Config.GRID_STEP)),
	)
	return int(_zones.get(cell, -1))


## Смотрит, как двигается игрок: стоит, кружит или прячется.
func _observe() -> void:
	var player := _player_node()
	if player == null or not is_instance_valid(player):
		return
	var speed := 0.0
	if player is CharacterBody3D:
		var velocity := (player as CharacterBody3D).velocity
		speed = Vector2(velocity.x, velocity.z).length()
	var hiding := false
	var cover := _nearest_cover(player.global_position)
	var hide_gap := 999.0
	if cover != null:
		hide_gap = cover.global_position.distance_to(player.global_position)
	if cover != null and hide_gap <= Config.HIDE_DISTANCE:
		hiding = true
	var now := Predict.now_msec if Predict.now_msec >= 0 else Time.get_ticks_msec()
	_samples.append({ "t": now, "s": speed, "h": hiding })
	var cutoff := now - int(Config.TACTIC_WINDOW * 1000.0)
	while _samples.size() > 0 and int(_samples[0]["t"]) < cutoff:
		_samples.pop_front()
	_mode = _mode_from_samples()


## По последним точкам игрока выбирает ответ тактики.
func _mode_from_samples() -> StringName:
	if _samples.size() < 8:
		return &"press"
	var hide_n := 0
	var still_n := 0
	var open_n := 0
	for row: Variant in _samples:
		var hiding: bool = row["h"]
		var speed := float(row["s"])
		if hiding:
			hide_n += 1
		elif speed < Config.STILL_SPEED:
			still_n += 1
		elif speed > 1.2:
			open_n += 1
	var count := float(_samples.size())
	if float(hide_n) / count > 0.6:
		return &"hide"
	if float(still_n) / count > 0.6:
		return &"still"
	if float(open_n) / count > 0.6:
		return &"circle"
	return &"press"


## Собирает пары: щит к стрелку, подрыв к укрытию.
func _mark_pairs() -> void:
	for body: Variant in _bodies:
		if not _alive(body):
			continue
		if _kind(body) != &"grenadier":
			continue
		var mate := _nearest_of(body, &"runner")
		if mate == null:
			mate = _nearest_of(body, &"charger")
		if mate != null:
			_favored[Steer.nid(mate)] = true


## Не больше трети пачки идёт вторым маршрутом, если он не длиннее основного в NAV_FLANK_STRETCH.
func _mark_flank(origin: Vector3) -> void:
	_flank.clear()
	if not Config.NAV_FLANK_ENABLE:
		return
	var blocked: Array = []
	var live := 0
	for body: Variant in _bodies:
		if not _alive_spatial(body):
			continue
		live += 1
		var spot := (body as Node3D).global_position
		if _line_open(spot, origin):
			continue
		if _nav != null and not bool(_nav.flank_ok(spot)):
			continue
		blocked.append(body)
	var cap := int(floor(float(maxi(live, 1)) * Config.FLANK_SHARE))
	for i: int in mini(cap, blocked.size()):
		_flank[Steer.nid(blocked[i])] = true


## Куда это тело хочет встать относительно игрока и своей роли.
func _wish_for(body: Variant, origin: Vector3, slot: int, total: int, player: Node) -> Vector3:
	if not _alive_spatial(body):
		return origin
	var role := _role(body)
	if (
		role == &"pressure"
		and player is Node3D
		and not Steer.slot_ok(body as Node3D, player as Node3D)
	):
		return origin
	var id: int = Steer.nid(body)
	if role == &"pressure":
		return _slot_post(body, player)
	if role == &"tank":
		var radius := Config.RING_RADIUS
		if _melee.has(id):
			radius = 1.15
		if _mode == &"still":
			radius *= float(Config.TACTIC_REACT[&"still"][&"ring"])
		if _favored.has(id) or (_flank.has(id) and not _melee.has(id)):
			var side := 1.0 if slot % 2 == 0 else -1.0
			var flank := _spin + side * PI * 0.5 + float(slot) * 0.2
			var reach := 1.2 if _melee.has(id) else 5.2
			return origin + Vector3(cos(flank), 0.0, sin(flank)) * reach
		var angle := _spin + TAU * float(slot) / float(total)
		return origin + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
	if role == &"fire" or role == &"grenade":
		return _fire_post(body, origin, player)
	if role == &"support":
		return _support_post(body, origin)
	if role == &"breaker":
		var cover := _nearest_cover(origin)
		if cover != null:
			return cover.global_position
		return origin
	return origin


## Поле тела — истина.
func _is_true(body: Node, key: StringName) -> bool:
	var raw: Variant = body.get(key)
	return raw is bool and raw == true


## Поле тела — ложь.
func _is_false(body: Node, key: StringName) -> bool:
	var raw: Variant = body.get(key)
	return raw is bool and raw == false


## Числовое поле тела. Иначе ноль.
func _num(body: Node, key: StringName) -> float:
	var raw: Variant = body.get(key)
	if raw is float or raw is int:
		return float(raw)
	return 0.0


## Слоты давления вокруг предсказанной точки, привязка к ходу игрока.
func _assign_slots(player: Node) -> void:
	var kept: Dictionary = { }
	var interceptors: Array = []
	var directs: Array = []
	var dogs: Array = []
	var chargers: Array = []
	for body: Variant in _bodies:
		if not _alive_spatial(body):
			continue
		if _role(body) != &"pressure":
			continue
		if player is Node3D and not Steer.slot_ok(body as Node3D, player as Node3D):
			continue
		var kind := _kind(body)
		if kind == &"swarm":
			dogs.append(body)
		elif kind == &"charger":
			chargers.append(body)
		elif kind == &"runner" and _is_true(body, &"intercept"):
			interceptors.append(body)
		else:
			directs.append(body)
	var face := Predict.heading()
	var yaw := atan2(face.x, face.z)
	_fill_slots(interceptors, player, yaw, _front_flank())
	_fill_slots(directs, player, yaw, _rear_bearings(directs.size()))
	_fill_slots(dogs, player, yaw, [])
	_fill_slots(chargers, player, yaw, _flank_bearings())
	for body: Variant in interceptors + directs + dogs + chargers:
		kept[Steer.nid(body)] = true
	var leftover: Array = _slot_ang.keys()
	for id: Variant in leftover:
		if not kept.has(int(id)):
			_slot_ang.erase(id)


## Посты огня: угол не меньше FIRE_MIN_ANGLE между однотипными, разные дистанции.
func _assign_fire(player: Node) -> void:
	var origin := (player as Node3D).global_position
	_place_posts(&"shooter", origin, Config.SHOOTER_POST_MIN, Config.SHOOTER_POST_MAX, false)
	_place_posts(&"sniper", origin, Config.SNIPER_POST_MIN, Config.SNIPER_POST_MAX, true)
	_place_posts(&"grenadier", origin, Config.GRENADE_POST_MIN, Config.GRENADE_POST_MAX, false)
	_place_posts(&"heavy", origin, Config.HEAVY_POST_MIN, Config.HEAVY_POST_MAX, false)
	_place_posts(&"elite", origin, Config.ELITE_POST_MIN, Config.ELITE_POST_MAX, false)


## Раздаёт углы и дистанции постов одному виду. opposite ставит снайперов напротив.
func _place_posts(
	kind: StringName,
	origin: Vector3,
	rmin: float,
	rmax: float,
	opposite: bool,
) -> void:
	var pack: Array = []
	for body: Variant in _bodies:
		if not _alive(body):
			continue
		if _kind(body) == kind:
			pack.append(body)
	if pack.is_empty():
		return
	if opposite and pack.size() >= 2:
		var first: Node3D = pack[0] as Node3D
		var base_d := first.global_position - origin
		base_d.y = 0.0
		var base := atan2(base_d.x, base_d.z)
		for i: int in pack.size():
			var node: Node = pack[i]
			var id: int = Steer.nid(node)
			_fire_ang[id] = base + float(i) * PI
			_fire_rad[id] = rmin + (rmax - rmin) * (0.28 + 0.5 * _hash01(id))
		return
	var rows: Array = []
	for body: Variant in pack:
		var node: Node3D = body as Node3D
		var d := node.global_position - origin
		d.y = 0.0
		rows.append({ "id": Steer.nid(node), "ang": atan2(d.x, d.z) })
	rows.sort_custom(
		func(a: Variant, b: Variant) -> bool:
			return float(a["ang"]) < float(b["ang"]),
	)
	var last := -10.0
	for row: Variant in rows:
		var ang: float = float(row["ang"])
		if last > -9.0:
			var gap := ang - last
			while gap < 0.0:
				gap += TAU
			if gap < Config.FIRE_MIN_ANGLE:
				ang = last + Config.FIRE_MIN_ANGLE
		last = ang
		var id: int = int(row["id"])
		_fire_ang[id] = ang
		_fire_rad[id] = rmin + (rmax - rmin) * (0.28 + 0.5 * _hash01(id))


## Дробь от нуля до единицы по nid, чтобы дистанция поста не прыгала.
func _hash01(id: int) -> float:
	var n: int = (id * 1103515245 + 12345) & 0x7fffffff
	return float(n) / 2147483647.0


## Перед и фланги для перехватчиков.
func _front_flank() -> Array[float]:
	var out: Array[float] = [0.0, 0.384, -0.384, 1.047, -1.047, 1.309, -1.309]
	return out


## Фланговые углы слотов для тарана.
func _flank_bearings() -> Array[float]:
	var out: Array[float] = [0.9, -0.9, 1.2, -1.2, 1.45, -1.45]
	return out


## Задние слоты для прямых боевиков.
func _rear_bearings(count: int) -> Array[float]:
	var raw: Array[float] = [3.1416, 2.618, -2.618, 2.2, -2.2, 1.833, -1.833]
	var out: Array[float] = []
	for index: int in maxi(count, 0):
		out.append(raw[index % raw.size()])
	return out


## Раздаёт уникальные углы пачке. Пустой шаблон — равномерно по кругу.
func _fill_slots(pack: Array, player: Node, yaw: float, template: Array[float]) -> void:
	if pack.is_empty():
		return
	var n := pack.size()
	var bearings: Array[float] = []
	if template.is_empty():
		for index: int in n:
			bearings.append(TAU * float(index) / float(n))
	elif n <= template.size():
		for index: int in n:
			bearings.append(template[index])
	else:
		for index: int in n:
			var spin := TAU * float(index / template.size()) * 0.12
			bearings.append(template[index % template.size()] + spin)
	bearings.sort()
	_spread_bearings(bearings)
	pack.sort_custom(
		func(a: Node, b: Node) -> bool:
			return _bearing_of(a, player) < _bearing_of(b, player),
	)
	for index: int in pack.size():
		var body: Node = pack[index]
		_slot_ang[Steer.nid(body)] = yaw + bearings[index]
		if _kind(body) == &"swarm":
			var span := Config.SWARM_SLOT_MAX - Config.SWARM_SLOT_MIN
			var ring := Config.SWARM_SLOT_MIN + span * (0.2 + 0.6 * float(index % 5) / 4.0)
			body.set_meta(&"slot_radius", ring)


## Раздвигает углы, чтобы соседи не ближе SLOT_MIN_ANGLE.
func _spread_bearings(bearings: Array[float]) -> void:
	if bearings.size() < 2:
		return
	var gap := Config.SLOT_MIN_ANGLE
	var cap := TAU / float(bearings.size())
	if cap < gap:
		gap = cap
	for _pass: int in 4:
		for index: int in bearings.size():
			var nxt := (index + 1) % bearings.size()
			var a := bearings[index]
			var b := bearings[nxt]
			var d := b - a
			if nxt == 0:
				d = b + TAU - a
			if d >= gap:
				continue
			var push := (gap - d) * 0.5
			bearings[index] = a - push
			bearings[nxt] = b + push


## Угол тела вокруг игрока.
func _bearing_of(body: Node, player: Node) -> float:
	var offset: Vector3 = (body as Node3D).global_position - (player as Node3D).global_position
	return atan2(offset.x, offset.z)


## Точка слота: с жетоном — ближе к игроку; без жетона — обход по кругу (SLOT_TANGENT).
func _slot_post(body: Variant, player: Node) -> Vector3:
	if not _alive(body) or not (body is Node3D) or player == null or not (player is Node3D):
		return Vector3.ZERO
	var id: int = Steer.nid(body)
	var kind := _kind(body)
	var here: Vector3 = (body as Node3D).global_position
	var now: Vector3 = (player as Node3D).global_position
	var gap := here.distance_to(now)
	if _num(body, &"peel") <= 0.0 and _melee.has(id) and kind == &"runner":
		return now
	var wait := Config.lead_time(kind)
	var origin := Predict.point(self, player as Node3D, wait, id)
	var yaw := float(_slot_ang.get(id, atan2(Predict.heading().x, Predict.heading().z)))
	if kind != &"swarm":
		yaw += _spin
	var radius := Config.slot_radius(kind)
	if kind == &"swarm" and body.has_meta(&"slot_radius"):
		radius = float(body.get_meta(&"slot_radius"))
	if kind == &"runner" and _is_true(body, &"intercept"):
		radius = 1.25
	if _melee.has(id) and kind != &"swarm":
		if not (
			kind == &"runner"
			and _is_true(body, &"intercept")
			and gap > Config.RUNNER_MELEE_RANGE
		):
			return now
	elif _mode == &"still" and kind != &"swarm":
		radius *= float(Config.TACTIC_REACT[&"still"][&"ring"])
	var dir := Vector3(sin(yaw), 0.0, cos(yaw))
	var post := origin + dir * radius
	if not _melee.has(id) and kind != &"swarm":
		post = _orbit_point(body as Node3D, origin, radius, kind)
	else:
		if not _melee.has(id):
			var tangent := Vector3(dir.z, 0.0, -dir.x)
			post += tangent * Config.SLOT_TANGENT
		post = _snap_floor(post, kind)
	if kind == &"swarm":
		post = _swarm_ring(post, origin, body)
	return post


## Освободившийся жетон — тому, кто ждал дольше. Дальше по дистанции.
func _assign_melee(order: Array, cap: int) -> void:
	var dt := Config.TACTICS_TICK
	var ranked: Array = []
	var i := 0
	for body: Variant in order:
		var id: int = Steer.nid(body)
		_melee_wait[id] = float(_melee_wait.get(id, 0.0)) + dt
		ranked.append({ "w": float(_melee_wait[id]), "i": i, "n": body })
		i += 1
	ranked.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			if float(a["w"]) == float(b["w"]):
				return int(a["i"]) < int(b["i"])
			return float(a["w"]) > float(b["w"]),
	)
	var given := 0
	for row: Variant in ranked:
		if given >= cap:
			break
		var body: Variant = row["n"]
		var id: int = Steer.nid(body)
		_melee[id] = true
		_melee_wait[id] = 0.0
		given += 1


## Без жетона: точка на окружности, угол копится в step, не каждый кадр goal.
func _advance_orbit() -> void:
	var player := _player_node()
	if player == null:
		return
	var origin := player.global_position
	var dt := Config.TACTICS_TICK
	for body: Variant in _bodies:
		if not _alive_spatial(body):
			continue
		if _role(body) != &"pressure":
			continue
		var spatial := body as Node3D
		if in_corridor(spatial.global_position):
			continue
		if not Steer.slot_ok(spatial, player as Node3D):
			continue
		var id: int = Steer.nid(body)
		if _melee.has(id):
			continue
		var radius := Config.slot_radius(_kind(body))
		if _danger() >= Config.RELOAD_LONG_DANGER:
			radius *= Config.RELOAD_ORBIT_SCALE
		_orbit_ensure(id, spatial, origin)
		var cool := float(_orbit_cool.get(id, 0.0))
		if cool > 0.0:
			_orbit_cool[id] = maxf(0.0, cool - dt)
		var dir_s := int(_orbit_dir.get(id, 1))
		if dir_s != 1 and dir_s != -1:
			dir_s = 1
		var yaw := float(_orbit_yaw[id])
		var omega := Config.SLOT_TANGENT / maxf(radius, 0.5)
		var ahead_yaw := yaw + float(dir_s) * omega * dt * 2.0
		var ahead := origin + Vector3(sin(ahead_yaw), 0.0, cos(ahead_yaw)) * radius
		if float(_orbit_cool.get(id, 0.0)) <= 0.0 and _orbit_blocked(spatial.global_position, ahead, body):
			dir_s = -dir_s
			_orbit_cool[id] = 1.5
		yaw += float(dir_s) * omega * dt
		_orbit_yaw[id] = yaw
		_orbit_dir[id] = dir_s


## Заводит угол обхода от текущего положения тела вокруг игрока.
func _orbit_ensure(id: int, spatial: Node3D, origin: Vector3) -> void:
	if _orbit_yaw.has(id):
		return
	var off := spatial.global_position - origin
	off.y = 0.0
	_orbit_yaw[id] = atan2(off.x, off.z) if off.length_squared() > 0.01 else 0.0
	_orbit_dir[id] = 1


## Точка обхода на кольце. Если snap уводит далеко, оставляет сырую точку.
func _orbit_point(spatial: Node3D, origin: Vector3, radius: float, kind: StringName) -> Vector3:
	var id: int = Steer.nid(spatial)
	_orbit_ensure(id, spatial, origin)
	var yaw := float(_orbit_yaw[id])
	var raw := origin + Vector3(sin(yaw), 0.0, cos(yaw)) * radius
	raw.y = spatial.global_position.y
	var snapped := _snap_floor(raw, kind)
	if snapped.distance_to(raw) > 0.85:
		return raw
	return snapped


## Обход упирается в стену или в тело с жетоном ближнего удара.
func _orbit_blocked(from: Vector3, to: Vector3, self_body: Variant) -> bool:
	if not _line_open(from, to):
		return true
	for other: Variant in _bodies:
		if other == self_body or not _alive_spatial(other):
			continue
		if not _melee.has(Steer.nid(other)):
			continue
		if (other as Node3D).global_position.distance_to(to) < 0.55:
			return true
	return false


## Слот собаки на кольце SWARM_SLOT_MIN–SWARM_SLOT_MAX по выданному углу, не по клетке snap.
func _swarm_ring(post: Vector3, origin: Vector3, body: Node) -> Vector3:
	var id := Steer.nid(body)
	var yaw := float(_slot_ang.get(id, 0.0))
	if not _slot_ang.has(id):
		var off := post - origin
		yaw = atan2(off.x, off.z)
	var ring := Config.SWARM_SLOT_MIN
	if body.has_meta(&"slot_radius"):
		ring = float(body.get_meta(&"slot_radius"))
	ring = clampf(ring, Config.SWARM_SLOT_MIN, Config.SWARM_SLOT_MAX)
	return origin + Vector3(sin(yaw), 0.0, cos(yaw)) * ring


## Кэш точек за низким укрытием. Без лучей: только координаты при генерации и при сломе.
func rebuild_low_posts() -> void:
	_low_posts.clear()
	for cover: Variant in _low_covers:
		if not is_instance_valid(cover) or not (cover is Node3D):
			continue
		var at := (cover as Node3D).global_position
		at.y = 0.0
		for i: int in 8:
			var yaw := float(i) * PI * 0.25
			var post := at + Vector3(sin(yaw), 0.0, cos(yaw)) * Config.LOW_COVER_REACH
			post.y = 0.0
			_low_posts.append(post)


## Копия точек вокруг низких укрытий.
func low_posts() -> Array:
	return _low_posts.duplicate()


## Запоминает низкое невзрывающееся укрытие и пересобирает точки.
func _note_low_cover(cover: Node3D) -> void:
	if not cover.has_method(&"is_low_cover"):
		return
	if not bool(cover.call(&"is_low_cover")):
		return
	if cover.get(&"explosive") == true:
		return
	if _low_covers.has(cover):
		return
	_low_covers.append(cover)
	rebuild_low_posts()


## Точка за низким укрытием в полосе дистанций поста. Нет подходящей — ноль.
func _snap_low_post(origin: Vector3, rmin: float, rmax: float) -> Vector3:
	var best := Vector3.ZERO
	var best_score := 1.0e9
	var found := false
	for cover: Variant in _low_covers:
		if not is_instance_valid(cover) or not (cover is Node3D):
			continue
		var at := (cover as Node3D).global_position
		at.y = 0.0
		var away := at - origin
		away.y = 0.0
		if away.length_squared() < Config.AIM_RAY_EPSILON:
			continue
		var post := at + away.normalized() * Config.LOW_COVER_REACH
		post.y = 0.0
		var dist := origin.distance_to(post)
		if dist < rmin or dist > rmax:
			continue
		var score := absf(dist - (rmin + rmax) * 0.5)
		if score < best_score:
			best_score = score
			best = post
			found = true
	return best if found else Vector3.ZERO


## Пост проёма в полосе дистанций. Нет подходящего — ноль.
func _snap_opening_post(origin: Vector3, rmin: float, rmax: float) -> Vector3:
	var best := Vector3.ZERO
	var best_score := 1.0e9
	var found := false
	for at: Vector3 in _opening_posts:
		var dist := origin.distance_to(at)
		if dist < rmin or dist > rmax:
			continue
		var score := absf(dist - (rmin + rmax) * 0.5)
		if score < best_score:
			best_score = score
			best = at
			found = true
	return best if found else Vector3.ZERO


## Точка стрелка: дистанция и укрытие.
func _fire_post(body: Node, origin: Vector3, _player: Node) -> Vector3:
	var id: int = Steer.nid(body)
	var kind := _kind(body)
	var rmin := Config.SHOOTER_POST_MIN
	var rmax := Config.SHOOTER_POST_MAX
	if kind == &"sniper":
		rmin = Config.SNIPER_POST_MIN
		rmax = Config.SNIPER_POST_MAX
	elif kind == &"grenadier":
		rmin = Config.GRENADE_POST_MIN
		rmax = Config.GRENADE_POST_MAX
	elif kind == &"heavy":
		rmin = Config.HEAVY_POST_MIN
		rmax = Config.HEAVY_POST_MAX
	elif kind == &"elite":
		rmin = Config.ELITE_POST_MIN
		rmax = Config.ELITE_POST_MAX
	var from := (body as Node3D).global_position - origin
	from.y = 0.0
	var yaw := atan2(from.x, from.z)
	if _fire_ang.has(id):
		yaw = float(_fire_ang[id])
	var r: float = (rmin + rmax) * 0.5
	if _fire_rad.has(id):
		r = float(_fire_rad[id])
	var paired := kind == &"shooter" and _nearest_of(body, &"shield") != null
	var far := _post_dirty.has(id) and not paired
	if far:
		if kind == &"sniper":
			var other := _nearest_of(body, &"sniper")
			if other != null:
				var away := (other as Node3D).global_position - origin
				away.y = 0.0
				yaw = atan2(-away.x, -away.z)
			else:
				yaw += PI * 0.55
			r = clampf(r + 2.4, rmin, rmax)
		else:
			yaw += Config.FIRE_MIN_ANGLE * 1.4
			r = clampf(r + 1.2, rmin, rmax)
		_post_dirty.erase(id)
	var dir := Vector3(sin(yaw), 0.0, cos(yaw))
	var old := (body as Node3D).global_position
	var snapped := _snap_low_post(origin, rmin, rmax)
	if snapped == Vector3.ZERO:
		snapped = _snap_opening_post(origin, rmin, rmax)
	for attempt: int in 4:
		var spin := dir.rotated(Vector3.UP, float(attempt) * Config.FIRE_MIN_ANGLE)
		var post := origin + spin * r
		if attempt == 0 and snapped != Vector3.ZERO:
			post = snapped
		post.y = 0.0
		post = Steer.inside(post, 1.0)
		var too_close := far and kind == &"sniper" and old.distance_to(post) < Config.SNIPER_REPOST
		if too_close and attempt < 6:
			continue
		if Steer.sees_from(body as Node3D, post, origin):
			return _snap_floor(post, kind)
	return _snap_floor(origin + dir * r, kind)


## Включена ли такая реакция на поведение игрока.
func _flag(key: StringName) -> bool:
	var value: Variant = _react(key, false)
	return value == true


## Карточка ответа на то, как ведёт себя игрок.
func _react(key: StringName, fallback: Variant) -> Variant:
	var row: Dictionary = Config.TACTIC_REACT.get(_mode, { })
	return row.get(key, fallback)


## Куда встать медику или призывателю.
func _support_post(body: Node, origin: Vector3) -> Vector3:
	var spot := (body as Node3D).global_position
	if _kind(body) == &"medic":
		if origin.distance_to(spot) < 6.0:
			var cover := _nearest_cover(spot)
			if cover != null:
				return cover.global_position
			var away := spot - origin
			away.y = 0.0
			if away.length_squared() < 0.01:
				away = Vector3.FORWARD
			return spot + away.normalized() * 4.0
		var heavy := _nearest_of(body, &"heavy")
		if heavy == null:
			heavy = _nearest_of(body, &"elite")
		if heavy != null:
			var back := (heavy as Node3D).global_position - origin
			back.y = 0.0
			if back.length_squared() < 0.01:
				back = Vector3.FORWARD
			return (heavy as Node3D).global_position + back.normalized() * 1.4
	var rear := spot - origin
	rear.y = 0.0
	if rear.length_squared() < 0.01:
		rear = Vector3.BACK
	var hold := 8.0
	if _kind(body) == &"officer":
		hold = Config.ELITE_POST_MIN + (Config.ELITE_POST_MAX - Config.ELITE_POST_MIN) * 0.5
		hold = clampf(hold, Config.ELITE_POST_MIN, Config.ELITE_POST_MAX)
	return origin + rear.normalized() * hold


## Раздаёт точкам пар их места.
func _apply_pairs(origin: Vector3) -> void:
	var used: Dictionary = { }
	for body: Variant in _bodies:
		if not _alive(body):
			continue
		if _kind(body) != &"shield":
			continue
		var shooter: Node = _nearest_free(body, &"shooter", used)
		if shooter == null:
			continue
		used[Steer.nid(shooter)] = true
		var away := (shooter as Node3D).global_position - origin
		away.y = 0.0
		if away.length_squared() < 0.04:
			away = Vector3.FORWARD
		else:
			away = away.normalized()
		var shooter_id: int = Steer.nid(shooter)
		if _post_dirty.has(shooter_id):
			away = away.rotated(Vector3.UP, 1.1)
			_post_dirty.erase(shooter_id)
		var shooter_goal := origin + away * Config.SHOOTER_POST_MIN
		var shield_goal := shooter_goal - away * 1.5
		_wish[Steer.nid(body)] = shield_goal
		_wish[Steer.nid(shooter)] = shooter_goal


## Сортирует тела по дистанции. Снайпер может идти первым.
func _by_distance(list: Array, origin: Vector3, snipers_first: bool) -> Array:
	var ranked: Array = []
	for body: Variant in list:
		if not _alive_spatial(body):
			continue
		var spot := (body as Node3D).global_position
		var score := origin.distance_squared_to(spot)
		if snipers_first and _kind(body) == &"sniper":
			score -= 100000.0
		if _favored.has(Steer.nid(body)):
			score -= 50000.0
		ranked.append({ "d": score, "n": body })
	ranked.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["d"]) < float(b["d"]),
	)
	var ordered: Array = []
	for row: Variant in ranked:
		ordered.append(row["n"])
	return ordered


## Ближайшее живое тело этой роли.
func _nearest_of(from: Variant, kind: StringName) -> Node:
	return _nearest_free(from, kind, { })


## Ближайшее тело роли, которое ещё не занято в пару.
func _nearest_free(from: Variant, kind: StringName, used: Dictionary) -> Node:
	var best: Node = null
	var best_d := 999999.0
	if not _alive_spatial(from):
		return null
	var origin := (from as Node3D).global_position
	for body: Variant in _bodies:
		if body == from or not _alive_spatial(body):
			continue
		if used.has(Steer.nid(body)):
			continue
		if _kind(body) != kind:
			continue
		var dist := origin.distance_squared_to((body as Node3D).global_position)
		if dist < best_d:
			best_d = dist
			best = body
	return best


## Ближайшее живое укрытие.
func _nearest_cover(origin: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := 999999.0
	for cover: Variant in _covers:
		if not is_instance_valid(cover):
			continue
		var node := cover as Node3D
		if node == null:
			continue
		var hp = node.get("hp")
		if hp != null and int(hp) <= 0:
			continue
		var dist := origin.distance_squared_to(node.global_position)
		if dist < best_d:
			best_d = dist
			best = node
	return best


## Тело видит точку сквозь один ящик.
func _sees(body: Variant, origin: Vector3) -> bool:
	if not _alive_spatial(body):
		return false
	return Steer.sees(body as Node3D, origin)


## Гранатомётчик видит укрытие или игрока за ним.
func _grenade_sees(body: Variant, origin: Vector3) -> bool:
	if not _alive_spatial(body):
		return false
	var cover := _nearest_cover(origin)
	if cover != null and Steer.sees(body as Node3D, cover.global_position):
		return true
	return _sees(body, origin)


## Сколько жетонов ближнего или дальнего боя на этом объекте.
func _token_cap(melee: bool) -> int:
	var row: Array = Config.MELEE_TOKENS if melee else Config.SHOT_TOKENS
	var floor := 0
	var tree := get_tree()
	if tree != null:
		var flow := tree.get_first_node_in_group(&"flow")
		if flow != null:
			var raw: Variant = flow.get(&"floor_index")
			if raw == null and flow.has_meta(&"floor_index"):
				raw = flow.get_meta(&"floor_index")
			if raw is int or raw is float:
				floor = clampi(int(raw), 0, row.size() - 1)
	return int(row[floor])


## Насколько опасна текущая перезарядка игрока.
func _danger() -> float:
	if _danger_override >= 0.0:
		return _danger_override
	var tree := get_tree()
	if tree == null:
		return 0.0
	var weapon := tree.get_first_node_in_group(&"weapon")
	if weapon == null:
		return 0.0
	var value: Variant = weapon.get(&"reload_danger")
	if value == null and weapon.has_meta(&"reload_danger"):
		value = weapon.get_meta(&"reload_danger")
	if value == null:
		return 0.0
	return float(value)


## Тело игрока.
func _player_node() -> Node3D:
	if _player != null and is_instance_valid(_player):
		return _player
	var tree := get_tree()
	if tree == null:
		return null
	_player = tree.get_first_node_in_group(&"player") as Node3D
	return _player


## Выкидывает мёртвые тела и сломанные укрытия из учёта.
func _prune() -> void:
	var kept: Array = []
	var stale: Array = []
	for body: Variant in _bodies:
		if _alive(body):
			kept.append(body)
		else:
			stale.append(body)
	for body: Variant in stale:
		unregister_body(body)
	_bodies = kept
	var covers: Array = []
	for cover: Variant in _covers:
		if is_instance_valid(cover):
			covers.append(cover)
	_covers = covers


## Вид тела.
func _kind(body: Variant) -> StringName:
	if not _ok(body):
		return &"runner"
	var value = (body as Object).get("kind")
	if value != null:
		return StringName(value)
	if body is Node:
		return StringName((body as Node).get_meta(&"kind", &"runner"))
	return &"runner"


## Роль тактики по виду: давление, огонь, щит, поддержка.
func _role(body: Variant) -> StringName:
	if not _ok(body):
		return &"pressure"
	return StringName(Config.TACTIC_ROLES.get(_kind(body), &"pressure"))


## Тикает поле расстояний к позиции игрока и красит штраф опасностей.
func _tick_nav(delta: float) -> void:
	if _nav == null:
		return
	var player := _player_node()
	if player == null:
		return
	_nav.tick(delta, player.global_position, Callable(self, &"_paint_hazard_cost"))


## Штраф активной плиты и горящей лужи. Вызов на тике карты и при возгорании лужи.
func note_hazard() -> void:
	if _nav == null:
		return
	_nav.note_cover_change()
	var player := _player_node()
	var at := player.global_position if player != null else Vector3.ZERO
	_nav.tick(0.0, at, Callable(self, &"_paint_hazard_cost"))


## Сбрасывает штраф и пишет nav_penalty активных опасностей.
func _paint_hazard_cost() -> void:
	if _nav == null:
		return
	_nav.clear_hazard_cost()
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group(&"hazards"):
		if node == null or not node.has_method(&"nav_penalty"):
			continue
		var extra: float = float(node.call(&"nav_penalty"))
		if extra <= 0.0:
			continue
		_nav.add_hazard_world((node as Node3D).global_position, extra)


## Точка охоты: ночью hunt_point, днём позиция игрока.
func _hunt_origin(body: Node, player: Node) -> Vector3:
	if player == null:
		return Vector3.ZERO
	var night := _night()
	if night != null and bool(night.call(&"active")):
		return night.call(&"hunt_point", body, player) as Vector3
	return (player as Node3D).global_position


## Ночью точка охоты далеко от живой позиции игрока.
func _night_lost(body: Node, player: Node) -> bool:
	var night := _night()
	if night == null or player == null or not bool(night.call(&"active")):
		return false
	var hunt: Vector3 = night.call(&"hunt_point", body, player)
	return hunt.distance_to((player as Node3D).global_position) > 0.8


## Узел ночи из контекста сцены или группы night.
func _night() -> Node:
	if SceneContext.current != null and SceneContext.current.get("night") != null:
		return SceneContext.current.night as Node
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group(&"night")


## Следующая точка по полю: широкий проход, узкий, фланг или удар по дереву.
func _flow_goal(body: Variant, spot: Vector3) -> Vector3:
	if not _alive_spatial(body):
		return spot
	var hunter := _player_node()
	var hunt := _anchor(body, hunter) if hunter != null else spot
	if in_corridor(spot) and (hunter == null or not same_room(body, hunter)):
		return hall_goal(body as Node3D, hunt)
	var kind := _kind(body)
	var id := Steer.nid(body)
	var wide := Config.nav_wide(kind)
	var player := hunter
	var rushing := player != null and Steer.rush_mode(body as Node3D, player as Node3D)
	var flank := (not rushing) and _flank.has(id) and bool(_nav.flank_ok(spot))
	if not _mem_los(body, player) and _sense.ready(Steer.nid(body)) and _nav != null:
		return _nav.step_to(spot, hunt)
	if rushing and player != null:
		hunt = _approach_spread(body, hunt)
		# Арена без зон: слотов нет, поле тянет в одну клетку игрока — идём к игроку с разносом.
		if not has_zones():
			if _nav != null and not bool(_nav.reachable(spot, false)):
				_try_break_cover(body)
				return _nav.step_to(_nav.snap_open(spot), hunt)
			return hunt
	if wide:
		if bool(_nav.reachable(spot, true)):
			return _nav.step_toward(spot, true, false)
		if bool(_nav.reachable(spot, false)):
			if Config.nav_squeeze(kind):
				return _nav.step_toward(spot, false, false)
			return _nav.nearest_wide(spot)
		_try_break_cover(body)
		return _nav.step_to(_nav.snap_open(spot), hunt)
	if not bool(_nav.reachable(spot, false)):
		_try_break_cover(body)
		return _nav.step_to(_nav.snap_open(spot), hunt)
	if flank:
		var side: Vector3 = _nav.step_toward(spot, false, true) as Vector3
		if side.distance_to(spot) < 0.25:
			return _nav.step_to(spot, hunt)
		return side
	var nxt: Vector3 = _nav.step_toward(spot, false, false) as Vector3
	if nxt.distance_to(spot) < 0.25:
		if spot.distance_to(hunt) > 1.0:
			return hunt
		return _nav.step_to(spot, hunt)
	return nxt


## Слышанный выстрел игрока: шина shot_fired только у ствола игрока.
func _on_player_shot(_is_ap: bool, place: Vector3, _direction: Vector3) -> void:
	note_player_shot(place)


## Выстрел: last_known только у тех, кто слышит с затуханием, не все в помещении.
func note_player_shot(place: Vector3) -> void:
	var reach: float = Config.HEAR_SHOT_AIR
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null and weapon.has_method(&"hear_scale"):
		reach *= float(weapon.call(&"hear_scale"))
	_mark_heard(place, reach)


## Взрыв игрока: база HEAR_BLAST, та же схема стен.
func note_player_blast(place: Vector3) -> void:
	_mark_heard(place, Config.HEAR_BLAST)


## last_known тела. Нет тела — далёкая метка.
func heard_at(body: Variant) -> Vector3:
	if not _alive_spatial(body):
		return Vector3(0.0, 9999.0, 0.0)
	return _sense.point(Steer.nid(body))


## У тела есть память с достаточной уверенностью.
func heard_known(body: Variant) -> bool:
	if not _alive_spatial(body):
		return false
	return _sense.informed(Steer.nid(body))


## Знает текущую или last_known позицию: смежность, взгляд, слух или дошедший сигнал.
func knows_player(body: Variant) -> bool:
	return heard_known(body)


## Снимок памяти тела.
func memory_of(body: Variant) -> Dictionary:
	if not _alive_spatial(body):
		return {}
	return _sense.snapshot(Steer.nid(body))


## Слышно ли событие между двумя точками с учётом стен.
func hear_can(from: Vector3, to: Vector3, base: float) -> bool:
	return _sense.hear_ok(from, to, base, Callable(self, &"_hear_hits"))


## Посты патруля зоны; пустая зона — общие посты арены.
func patrol_posts(zone: int) -> Array:
	var bag: Array = _sense.posts.get(zone, []) as Array
	if bag.is_empty():
		return _sense.posts.get(-1, []) as Array
	return bag


## Пишет слух тем, кто слышит, и ставит передачу соседям.
func _mark_heard(place: Vector3, base: float) -> void:
	var player := _player_node()
	var known := player.global_position if player != null else place
	for item: Variant in _bodies:
		if not _alive_spatial(item):
			continue
		var body := item as Node3D
		var id: int = Steer.nid(body)
		var kind := _kind(body)
		if not _sense.hear_ok(place, body.global_position, base, Callable(self, &"_hear_hits")):
			continue
		var hit: Vector2i = _hear_hits(place, body.global_position)
		_sense.mark_heard(id, known, place.distance_to(body.global_position), hit.x, kind)
		if has_zones():
			_sense.queue_signal(
				id,
				body.global_position,
				_bodies,
				_sense.point(id),
				float(_sense.spread.get(id, 0.0)),
				Config.MEM_HEAR_CONF
			)
		else:
			_sense.queue_share(
				id, _bodies, _sense.point(id), float(_sense.spread.get(id, 0.0)), Config.MEM_HEAR_CONF
			)


## Гасит уверенность, доставляет очередь сигнала и отмечает тех, кто видит игрока.
func _tick_sense(delta: float) -> void:
	_sense.tick(delta)
	_sense.flush_share(_bodies)
	var player := _player_node()
	if player == null:
		return
	## Арена без графа: старый обмен 8 м, без смежности и волны.
	if not has_zones():
		for item: Variant in _bodies:
			if not _alive_spatial(item):
				continue
			var body := item as Node3D
			if not _mem_los(body, player):
				continue
			var id := Steer.nid(body)
			_sense.mark_seen(id, player.global_position)
			_sense.queue_share(id, _bodies, player.global_position, 0.0, 1.0)
		return
	_apply_zone_knowledge(player)
	var any_see := false
	for item: Variant in _bodies:
		if not _alive_spatial(item):
			continue
		var body := item as Node3D
		if not _mem_los(body, player):
			continue
		any_see = true
		var id := Steer.nid(body)
		var was_seen: bool = StringName(_sense.src.get(id, &"")) == &"seen" and _sense.informed(id)
		_sense.mark_seen(id, player.global_position)
		if not was_seen:
			_sense.queue_signal(id, body.global_position, _bodies, player.global_position, 0.0, 1.0)
	if any_see:
		_sense.refresh_known(player.global_position)


## Пишет живую точку тем, кто в комнате игрока или в смежной. Сигнал не ставит.
func _apply_zone_knowledge(player: Node) -> void:
	if player == null or not has_zones():
		return
	for item: Variant in _bodies:
		if not _alive_spatial(item):
			continue
		var zbody := item as Node3D
		if not _knows_by_zone(zbody, player):
			continue
		var zid := Steer.nid(zbody)
		_sense.mark_zone(zid, player.global_position)


## Тело видит игрока. Ночью без ПНВ взгляд в память не пишется.
func _mem_los(body: Variant, player: Node) -> bool:
	if not _alive_spatial(body) or player == null:
		return false
	var night := _night()
	var night_on := night != null and bool(night.call(&"active"))
	if night_on and not Catalog.nvg(_kind(body)):
		## Ночью не дневной луч: только конус/близко/вспышка. Иначе goal() шлёт на угол арены.
		return bool(night.call(&"sees_player", body, player))
	return _sees(body, (player as Node3D).global_position)


## Точка цели: живой игрок при взгляде, иначе last_known, иначе позиция игрока.
func _anchor(body: Variant, player: Node) -> Vector3:
	var id := Steer.nid(body)
	if _mem_los(body, player) and player != null:
		return (player as Node3D).global_position
	if _sense.ready(id):
		return _sense.point(id)
	if player != null:
		return (player as Node3D).global_position
	return Vector3.ZERO


## Fire-кольцо в комнате охоты, не в коридоре и не в чужой зоне.
func _fire_ring(body: Variant, hunt: Vector3) -> Vector3:
	var kind := _kind(body)
	var rad := Config.SHOOTER_POST_MIN
	if kind == &"sniper":
		rad = Config.SNIPER_POST_MIN
	elif kind == &"grenadier":
		rad = Config.GRENADE_POST_MIN
	var pz := _zone_at(hunt)
	var into := Vector3.LEFT
	if body is Node3D:
		into = hunt - (body as Node3D).global_position
		into.y = 0.0
		if into.length_squared() < 0.04:
			into = Vector3.LEFT
		else:
			into = into.normalized()
	var hold := hunt + into * rad
	if in_corridor(hold) or (pz >= 0 and _zone_at(hold) != pz):
		var id0 := Steer.nid(body) % 8
		for n: int in 8:
			var yaw := float((id0 + n) % 8) * PI * 0.25
			var cand := hunt + Vector3(sin(yaw), 0.0, cos(yaw)) * rad
			if in_corridor(cand):
				continue
			if pz >= 0 and _zone_at(cand) != pz:
				continue
			hold = cand
			break
	if not in_corridor(hold):
		var opened := _open_post(hold, kind)
		if not in_corridor(opened) and (pz < 0 or _zone_at(opened) == pz):
			hold = opened
	return hold


## Ход по памяти: пост, обход last_known, коридор или поле.
func _memory_goal(body: Variant, spot: Vector3, player: Node) -> Vector3:
	var id := Steer.nid(body)
	if not _sense.ready(id) and not _mem_los(body, player):
		return _zone_patrol(body, spot)
	var hunt := _anchor(body, player)
	var kind := _kind(body)
	var role := _role(body)
	if role == &"fire" or role == &"grenade" or role == &"support":
		## Коридор: если уже у комнаты игрока — пост в комнате, иначе ось.
		if _in_hall_or_gap(spot):
			if (
				player != null
				and same_room(body, player)
				and spot.distance_to(hunt) <= Config.SHOOTER_POST_MIN + Config.GRID_STEP
			):
				return _fire_ring(body, hunt)
			return hall_goal(body as Node3D, hunt)
		## Чужая комната: сначала проём и ось, даже если игрок виден сквозь коридор.
		if player != null and not same_room(body, player):
			return _zone_patrol(body, spot)
		if _mem_los(body, player):
			var wish := _snap_floor(_wish.get(id, hunt), kind)
			if in_corridor(wish):
				return _fire_ring(body, hunt)
			if _nav != null:
				return _nav.step_to(spot, wish)
			return wish
		return _fire_ring(body, hunt)
	if not _sense.may_chase(id) and not _mem_los(body, player):
		var spr := float(_sense.spread.get(id, 0.0))
		var hold := _open_post(_sense.circle_point(id, hunt, spr), kind)
		if _nav != null:
			return _nav.step_to(spot, hold)
		return hold
	if in_corridor(spot):
		return hall_goal(body as Node3D, hunt)
	if _nav != null:
		if _mem_los(body, player):
			return _flow_goal(body, spot)
		return _nav.step_to(spot, hunt)
	return hunt


## Нет ready: знание по смежности ведёт коридором к игроку; иначе поиск и сектор.
func _zone_patrol(body: Variant, spot: Vector3) -> Vector3:
	var player := _player_node()
	if player != null and _in_hall_or_gap(spot):
		return hall_goal(body as Node3D, player.global_position)
	var zone := _zone_at(spot)
	## Та же комната: стрелок на кольце поста, ближний — к игроку.
	if zone >= 0 and player != null and _zone_at(player.global_position) == zone:
		var role := _role(body)
		if role == &"fire" or role == &"grenade" or role == &"support":
			return _fire_ring(body, player.global_position)
		if _nav != null:
			return _nav.step_to(spot, player.global_position)
		return player.global_position
	var id := Steer.nid(body)
	## Смежность уже дала точку: транзит к игроку, не толпа на поиске.
	if player != null and _sense.informed(id) and not _hall_boxes.is_empty():
		var door := _door_post(body as Node, zone)
		door.y = spot.y
		var gap := Vector3(door.x - spot.x, 0.0, door.z - spot.z).length()
		if gap >= 1.35:
			return door
		return hall_goal(body as Node3D, player.global_position)
	return _idle_search(body, spot, zone)


## Контактные обыскивают комнаты; дальние ходят сектором у поста; щит у проёма сбоку.
func _idle_search(body: Variant, spot: Vector3, zone: int) -> Vector3:
	var kind := _kind(body)
	if _search_contact(kind):
		return _contact_search(body as Node, spot, zone)
	if kind == &"shield":
		return _shield_watch(body as Node, spot, zone)
	## Дальние без знания не ищут чужие комнаты, но к известному игроку идут на пост по графу.
	if (
		kind == &"shooter"
		or kind == &"sniper"
		or kind == &"grenadier"
		or kind == &"heavy"
		or kind == &"elite"
		or kind == &"officer"
	):
		var player := _player_node()
		if player != null and not _hall_boxes.is_empty():
			var door := _door_post(body, zone)
			door.y = spot.y
			if Vector3(door.x - spot.x, 0.0, door.z - spot.z).length() >= 1.35:
				return door
			return hall_goal(body as Node3D, player.global_position)
		return _sector_hold(body as Node, spot, zone)
	if kind == &"medic" or kind == &"summoner":
		return _sector_hold(body as Node, spot, zone)
	var post: Vector3 = _sense.next_post(Steer.nid(body), zone, spot)
	return _open_post(post, kind)


## Боевик, собаки, таран, подрывник и диверсант ищут по графу.
func _search_contact(kind: StringName) -> bool:
	return (
		kind == &"runner"
		or kind == &"swarm"
		or kind == &"charger"
		or kind == &"sapper"
		or kind == &"saboteur"
	)


## Обыск комнаты несколько секунд, затем соседняя где давно не искали, не больше SEARCH_ROOM_CAP.
func _contact_search(body: Node, spot: Vector3, zone: int) -> Vector3:
	var id := Steer.nid(body)
	if zone < 0:
		var player := _player_node()
		if player != null:
			return hall_goal(body as Node3D, player.global_position)
		return spot
	if int(_search_zone.get(id, -99)) != zone or not _search_until.has(id):
		if _search_count(zone) >= Config.SEARCH_ROOM_CAP:
			var nxt := _least_searched_near(zone, id)
			if nxt != zone:
				return _door_toward(body, zone, nxt)
		_search_zone[id] = zone
		var span := Config.SEARCH_ROOM_TIME_MAX - Config.SEARCH_ROOM_TIME_MIN
		var wait := Config.SEARCH_ROOM_TIME_MIN + span * float(absi(id) % 5) / 4.0
		_search_until[id] = _sense.clock + wait
		_search_spot[id] = _pick_search_point(id, zone, spot)
	if _sense.clock >= float(_search_until.get(id, 0.0)):
		_zone_search_at[zone] = _sense.clock
		_search_until.erase(id)
		var nxt2 := _least_searched_near(zone, id)
		_search_zone.erase(id)
		if nxt2 != zone:
			return _door_toward(body, zone, nxt2)
		_search_zone[id] = zone
		_search_until[id] = _sense.clock + Config.SEARCH_ROOM_TIME_MIN
	var want: Vector3 = _search_spot.get(id, spot)
	if spot.distance_to(want) < 0.85:
		_search_spot[id] = _pick_search_point(id, zone, spot)
		want = _search_spot[id]
	want.y = spot.y
	if _nav != null:
		return _nav.step_to(spot, want)
	return want


## Стрелок и поддержка: 2–3 точки вокруг поста комнаты, чужие комнаты не ищут.
func _sector_hold(body: Node, spot: Vector3, zone: int) -> Vector3:
	var id := Steer.nid(body)
	var kind := _kind(body)
	var anchor := _open_post(_sense.next_post(id, zone, spot), kind)
	if zone >= 0 and _zone_at(anchor) != zone:
		anchor = spot
	var i := absi(id) % 3
	var yaw := float(i) * TAU / 3.0 + _sense.clock * 0.05
	var hold := anchor + Vector3(sin(yaw), 0.0, cos(yaw)) * Config.SEARCH_SECTOR_RADIUS
	hold = _open_post(hold, kind)
	if in_corridor(hold) or (zone >= 0 and _zone_at(hold) != zone):
		hold = anchor
	hold.y = spot.y
	return hold


## Щит у фронта своей комнаты, сбоку от проёма, не в щели двери.
func _shield_watch(body: Node, spot: Vector3, zone: int) -> Vector3:
	if zone < 0:
		return spot
	var door := _door_post(body, zone)
	var side := Vector3(door.z - spot.z, 0.0, spot.x - door.x)
	if side.length_squared() < 0.04:
		side = Vector3.RIGHT
	else:
		side = side.normalized()
	var hold := door + side * 2.2
	hold.y = spot.y
	if in_corridor(hold) or _zone_at(hold) != zone:
		hold = door + (spot - door).normalized() * 2.0
		hold.y = spot.y
	return _open_post(hold, &"shield")


## Сколько тел сейчас ищут эту зону.
func _search_count(zone: int) -> int:
	var n := 0
	for key: Variant in _search_zone.keys():
		if int(_search_zone[key]) == zone:
			n += 1
	return n


## Соседняя или своя зона, где дольше не искали. Свободнее SEARCH_ROOM_CAP.
func _least_searched_near(zone: int, id: int) -> int:
	var best := zone
	var best_t := float(_zone_search_at.get(zone, 0.0))
	var hops: Array[int] = _neighbor_zones(zone)
	hops.append(zone)
	for hop: int in hops:
		if hop != zone and _search_count(hop) >= Config.SEARCH_ROOM_CAP:
			continue
		var t := float(_zone_search_at.get(hop, 0.0))
		if t < best_t - 0.01 or (is_equal_approx(t, best_t) and hop != zone and (id % 2) == 0):
			best = hop
			best_t = t
	return best


## К проёму соседней зоны, затем ось коридора.
func _door_toward(body: Node, from_z: int, to_z: int) -> Vector3:
	var here := (body as Node3D).global_position
	var box := _hall_ab(from_z, to_z)
	if box.is_empty():
		return here
	var mouth := _mouth(box, here)
	mouth.y = here.y
	if Vector3(mouth.x - here.x, 0.0, mouth.z - here.z).length() >= 1.35:
		return mouth
	var mid := _axis_point(box, 0.5)
	mid.y = here.y
	return hall_goal(body as Node3D, mid)


## Точка обыска: пол, не угол, не устье, не куча.
func _pick_search_point(id: int, zone: int, here: Vector3) -> Vector3:
	var bag: Array = _search_points(zone)
	if bag.is_empty():
		return _open_post(here, &"runner")
	var i := absi(id + int(_sense.clock)) % bag.size()
	var want: Vector3 = bag[i]
	want.y = here.y
	return want


## Достижимые точки комнаты для обыска.
func _search_points(zone: int) -> Array:
	var out: Array = []
	var raw: Array = _sense.posts.get(zone, []) as Array
	for item: Variant in raw:
		if not (item is Vector3):
			continue
		var p: Vector3 = item
		if in_corridor(p):
			continue
		if zone >= 0 and _zone_at(p) != zone:
			continue
		if _nav != null and _nav.is_corner(p):
			continue
		if _near_mouth(p):
			continue
		out.append(p)
	if out.size() >= 2:
		return out
	return raw


## Точка слишком близко к устью коридора.
func _near_mouth(world: Vector3) -> bool:
	for box: Dictionary in _hall_boxes:
		if world.distance_to(_mouth(box, world)) < 2.0:
			return true
	return false


## Стены — клетки вне пола или ядро; дверь — смена комнаты/коридора на открытой клетке.
func _hear_hits(from: Vector3, to: Vector3) -> Vector2i:
	var walls := 0
	var doors := 0
	var cells := _segment(_cell(from), _cell(to))
	var prev_z := _zone_at(from)
	var prev_hall := in_corridor(from)
	for i: int in cells.size():
		if i == 0 or i == cells.size() - 1:
			continue
		var cell: Vector2i = cells[i]
		var world := _world(cell)
		var wall := false
		if _grid != null and _inside(cell) and _grid.is_point_solid(cell):
			var raw := Vector2i(cell.x - _shift, cell.y - _shift)
			if _zones.is_empty() or not _zones.has(raw):
				wall = true
		if wall:
			walls += 1
			if walls + doors > Config.HEAR_MAX_HITS:
				return Vector2i(walls, doors)
			continue
		var z := _zone_at(world)
		var hall := in_corridor(world)
		if hall != prev_hall or (z != prev_z and z >= 0 and prev_z >= 0):
			doors += 1
			if walls + doors > Config.HEAR_MAX_HITS:
				return Vector2i(walls, doors)
		prev_z = z
		prev_hall = hall
	return Vector2i(walls, doors)


## Точка в углу двух стен по полю.
func _post_is_corner(world: Vector3) -> bool:
	return _nav != null and bool(_nav.is_corner(world))


## Сдвигает точку поста из угла.
func _post_uncorner(world: Vector3) -> Vector3:
	return _open_post(world, &"runner")


## Рядом с точкой стоит укрытие.
func _post_in_cover(world: Vector3) -> bool:
	for cover: Variant in _covers:
		if cover is Node3D and (cover as Node3D).global_position.distance_to(world) < 1.1:
			return true
	return false


## Если постов мало, набирает открытые клетки арены не в углу.
func _fill_arena_posts() -> void:
	if _grid == null:
		return
	var keys: Array = _sense.posts.keys()
	if keys.is_empty():
		keys = [-1]
	for zkey: Variant in keys:
		var z := int(zkey)
		var picked: Array = (_sense.posts.get(z, []) as Array).duplicate()
		var region := _grid.region
		for gz: int in range(region.position.y, region.position.y + region.size.y, 1):
			for gx: int in range(region.position.x, region.position.x + region.size.x, 1):
				if picked.size() >= 8:
					break
				var cell := Vector2i(gx, gz)
				if not _inside(cell) or _grid.is_point_solid(cell):
					continue
				var world := _world(cell)
				if z >= 0 and _zone_at(world) != z:
					continue
				if in_corridor(world) or _post_is_corner(world) or _post_in_cover(world):
					continue
				world = _open_post(world, &"runner")
				var ok := true
				for other: Variant in picked:
					if (other as Vector3).distance_to(world) < Config.MEM_POST_GAP:
						ok = false
						break
				if not ok:
					continue
				picked.append(world)
			if picked.size() >= 8:
				break
		_sense.posts[z] = picked


## Пост не в углу и не впритык к стене.
func _open_post(at: Vector3, kind: StringName) -> Vector3:
	if _nav == null:
		return at
	var pad := Config.body_radius(kind) + Config.POST_WALL_PAD
	if _nav.has_method(&"uncorner"):
		return _nav.uncorner(at, pad)
	if _nav.has_method(&"clear_wall"):
		return _nav.clear_wall(at, pad)
	return at


## Транзит без слотов: цель — игрок, тела чуть в стороне, чтобы не схлопнуться в одну точку.
func _approach_spread(body: Variant, hunt: Vector3) -> Vector3:
	if not _alive(body) or not (body is Node3D):
		return hunt
	var here := (body as Node3D).global_position
	var to := hunt - here
	to.y = 0.0
	if to.length_squared() < 0.04:
		return hunt
	var fwd := to.normalized()
	var side := Vector3(-fwd.z, 0.0, fwd.x)
	var k := (Steer.nid(body) % 7) - 3
	var span := 1.15 if not has_zones() else 0.65
	return hunt + side * float(k) * span


## Обновляет посты проёмов рядом со сломанным укрытием.
func _refresh_openings_near(place: Vector3) -> void:
	if _nav == null:
		return
	var keep: Array[Vector3] = []
	for at: Vector3 in _opening_posts:
		if at.distance_to(place) > Config.GRID_STEP * 2.0:
			keep.append(at)
	for at: Vector3 in _nav.neighbor_posts(place, Config.GRID_STEP * 2.5):
		keep.append(at)
	_opening_posts = keep


## Пустой обработчик: слом укрытия путь больше не пересчитывает здесь.
func _try_break_skip() -> void:
	pass


## Ломает только дерево, если другого пути нет. Бочки и металл не бьют.
func _try_break_cover(body: Variant) -> void:
	if not _alive(body) or not (body is Node3D):
		return
	var spot := (body as Node3D).global_position
	var best: Node3D = null
	var best_d := 99.0
	for cover: Variant in _covers:
		if not is_instance_valid(cover) or not (cover is Node3D):
			continue
		var node := cover as Node3D
		if bool(node.get(&"explosive")):
			continue
		if bool(node.get(&"prop")):
			continue
		var mat := StringName(str(node.get(&"material_id")))
		if mat != &"wood":
			continue
		if StringName(str(node.get(&"plate_kind"))) == &"roof":
			continue
		var d := spot.distance_to(node.global_position)
		if d < best_d:
			best_d = d
			best = node
	if best == null or best_d > Config.GRID_STEP * 2.2:
		return
	var nearest := _nearest_breaker(best.global_position)
	if nearest != body:
		return
	var dmg := Config.RUNNER_MELEE_DAMAGE
	var melee: Variant = body.get(&"melee_damage")
	if melee is int or melee is float:
		dmg = int(melee)
	if dmg <= 0:
		var shot: Variant = body.get(&"shot_damage")
		if shot is int or shot is float:
			dmg = int(shot)
	if dmg <= 0:
		dmg = Config.RUNNER_MELEE_DAMAGE
	if best.has_method(&"take_damage"):
		best.call(&"take_damage", dmg, "враг")


## Ближайшее живое тело к точке, оно бьёт дерево.
func _nearest_breaker(at: Vector3) -> Node:
	var best: Node = null
	var best_d := 99.0
	for body: Variant in _bodies:
		if not _alive_spatial(body):
			continue
		var d := (body as Node3D).global_position.distance_to(at)
		if d < best_d:
			best_d = d
			best = body
	return best
