## Ход, жетоны ближнего боя, потолок стрелков, линия щита, сетка, взгляд.
## Проверка, в игру не входит. Док: docs/IMPLEMENTED.md › Враги и помещения
## Док: docs/DESIGN_BIBLE.md › 6. Враги. Проверка, в игру не входит
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")

var _phase := 0
var _bad := 0
var _tactics: Node
var _player: Node3D
var _los_body: Node3D
var _wall: StaticBody3D


func _process(_delta: float) -> bool:
	if _phase == 0:
		_phase = 1
		_boot()
		_bad += _reactions()
		_bad += _stuck()
		_bad += _orbit_token()
		_bad += _tokens()
		_bad += _shooters()
		_bad += _roles()
		_bad += _combo()
		_bad += _paths()
		_prepare_wall()
		return false
	_bad += _sight()
	_finish()
	return true


func _reactions() -> int:
	var bad := 0
	for key: StringName in [&"hide", &"circle", &"still"]:
		var row: Dictionary = Config.TACTIC_REACT[key]
		if String(row.get(&"when", "")).is_empty() or String(row.get(&"answer", "")).is_empty():
			push_error("в таблице реакций нет ответа для %s" % String(key))
			bad += 1
	var circle: Dictionary = Config.TACTIC_REACT[&"circle"]
	if float(circle.get(&"lead", 0.0)) <= 0.0 or circle.get(&"repost", false) != true:
		push_error("кружение не перерезает путь упреждением")
		bad += 1
	var still: Dictionary = Config.TACTIC_REACT[&"still"]
	if still.get(&"sniper", false) != true or still.get(&"pressure", false) != true:
		push_error("стояние не собирает давление и снайпера")
		bad += 1
	var hiding: Dictionary = Config.TACTIC_REACT[&"hide"]
	if hiding.get(&"flank", false) != true or hiding.get(&"cover", false) != true:
		push_error("прятки не бьют укрытие с фланга")
		bad += 1
	return bad


func _boot() -> void:
	_player = Node3D.new()
	root.add_child(_player)
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	root.add_child(_tactics)
	_tactics.set_process(false)
	_tactics.call(&"bind", { "radius": 12 })
	_tactics.call(&"set_player", _player)
	_tactics.call(&"set_danger", 0.0)


func _stuck() -> int:
	var bodies: Array[Node3D] = []
	for index: int in 40:
		var angle := TAU * float(index) / 40.0
		bodies.append(_actor(&"runner", Vector3(cos(angle) * 16.0, 0.0, sin(angle) * 16.0)))
	var history: Array = []
	var hops: Array = []
	for _sample: int in 40:
		history.append([])
		hops.append([])
	var last_goal: Array = []
	last_goal.resize(40)
	for frame: int in 160:
		if frame % 8 == 0:
			_tactics.call(&"step")
		for index: int in bodies.size():
			var body := bodies[index]
			var posted: Variant = _tactics.call(&"goal", body)
			last_goal[index] = posted
			var hop_len := 0.0
			if posted is Vector3:
				var step := posted as Vector3
				step.y = body.global_position.y
				var delta := step - body.global_position
				delta.y = 0.0
				var length := delta.length()
				if length > 0.001:
					var hop := minf(length, Config.RUNNER_SPEED * 0.05)
					hop_len = hop
					body.global_position += delta / length * hop
			if frame >= 120:
				history[index].append(body.global_position)
				hops[index].append(hop_len)
	var bad := 0
	for index: int in bodies.size():
		var trail: Array = history[index]
		if trail.size() < 31:
			bad += 1
			continue
		for start: int in trail.size() - 30:
			var moved := (trail[start] as Vector3).distance_to(trail[start + 30])
			if moved <= 0.2:
				_dump_stuck(index, bodies[index], last_goal[index], moved, hops[index], start)
				push_error("враг %d стоял %.2f м за 1.5 с" % [index, moved])
				bad += 1
				break
	_drop(bodies)
	return bad


## Класс, состояние, цель и почему ход короче порога 0,2 м / 1,5 с.
func _dump_stuck(index: int, body: Node3D, posted: Variant, moved: float, hop_trail: Array, start: int) -> void:
	var kind: StringName = StringName(body.get_meta(&"kind", &"?"))
	var role: Variant = _tactics.call(&"_role", body)
	var spot := body.global_position
	var zone: int = int(_tactics.call(&"_zone_at", spot))
	var rst := &"none"
	var rooms: Variant = _tactics.get("_rooms_ctl")
	if rooms != null and zone >= 0 and rooms.has_method(&"state_of"):
		rst = rooms.call(&"state_of", zone) as StringName
	var goal_s := "null"
	var gap := -1.0
	if posted is Vector3:
		goal_s = str(posted)
		gap = spot.distance_to(posted as Vector3)
	var hop_sum := 0.0
	var hop_n := 0
	var i0 := maxi(start, 0)
	var i1 := mini(start + 30, hop_trail.size())
	for i: int in range(i0, i1):
		hop_sum += float(hop_trail[i])
		hop_n += 1
	var why := "цель рядом, hop≈0"
	if posted == null:
		why = "goal=null"
	elif posted is Vector3 and gap > 0.25:
		why = "цель далеко, hop режется"
	var player: Node3D = _player
	var rush := false
	var slot := false
	if player != null:
		rush = Steer.rush_mode(body, player)
		slot = Steer.slot_ok(body, player)
	var nav: Variant = _tactics.call(&"nav_field")
	var reach := false
	if nav != null:
		reach = bool(nav.reachable(spot, false))
	print(
		"TACTICS stuck i=%d class=%s role=%s room=%s zone=%d pos=%.2f,%.2f goal=%s gap=%.3f moved=%.3f hop_sum=%.3f n=%d rush=%s slot=%s reach=%s why=%s dur=1.5s"
		% [index, String(kind), str(role), String(rst), zone, spot.x, spot.z, goal_s, gap, moved, hop_sum, hop_n, str(rush), str(slot), str(reach), why]
	)


## 6 боевиков / 3 жетона: очередь по ожиданию. Без жетона за 3 с обход ≥0,6 м, ≤2 разворотов.
func _orbit_token() -> int:
	_player.global_position = Vector3.ZERO
	_tactics.call(&"set_danger", 0.0)
	var pack: Array[Node3D] = []
	for index: int in 6:
		var yaw := TAU * float(index) / 6.0
		pack.append(_actor(&"runner", Vector3(cos(yaw) * 3.5, 0.0, sin(yaw) * 3.5)))
	var got: Array[int] = []
	var wait_s: Array[float] = []
	got.resize(6)
	wait_s.resize(6)
	for index: int in 6:
		got[index] = 0
		wait_s[index] = 0.0
	for _tick: int in 50:
		_tactics.call(&"step")
		for index: int in 6:
			if bool(_tactics.call(&"allow_melee", pack[index])):
				got[index] += 1
			else:
				wait_s[index] += Config.TACTICS_TICK
	var bad := 0
	for index: int in 6:
		print("TACTICS token i=%d got=%d wait=%.1f" % [index, got[index], wait_s[index]])
		if got[index] <= 0:
			push_error("боевик %d не получил жетон за 20 с" % index)
			bad += 1
	var walker: Node3D = null
	_tactics.call(&"step")
	for index: int in 6:
		if not bool(_tactics.call(&"allow_melee", pack[index])):
			walker = pack[index]
			break
	if walker == null:
		push_error("нет боевика без жетона для обхода")
		_drop(pack)
		return bad + 1
	var trail: Array[Vector3] = []
	var yaws: Array[float] = []
	for frame: int in 60:
		if frame % 8 == 0:
			_tactics.call(&"_advance_orbit")
		var posted: Variant = _tactics.call(&"goal", walker)
		if posted is Vector3:
			var step := posted as Vector3
			step.y = walker.global_position.y
			var delta := step - walker.global_position
			delta.y = 0.0
			var length := delta.length()
			if length > 0.001:
				var hop := minf(length, Config.RUNNER_SPEED * 0.05)
				walker.global_position += delta / length * hop
		trail.append(walker.global_position)
		var to := walker.global_position - _player.global_position
		yaws.append(atan2(to.x, to.z))
	var moved := trail[0].distance_to(trail[trail.size() - 1])
	var flips := 0
	for i: int in range(1, yaws.size()):
		if absf(angle_difference(yaws[i], yaws[i - 1])) > PI * 0.5:
			flips += 1
	print("TACTICS orbit moved=%.2f flips=%d" % [moved, flips])
	if moved < 0.6:
		push_error("без жетона за 3 с смещение %.2f м" % moved)
		bad += 1
	if flips > 2:
		push_error("без жетона разворотов %d за 3 с" % flips)
		bad += 1
	_drop(pack)
	return bad


func _tokens() -> int:
	_player.global_position = Vector3.ZERO
	_tactics.call(&"set_danger", 0.0)
	var bodies: Array[Node3D] = []
	for index: int in 8:
		bodies.append(_actor(&"runner", Vector3(0.0, 0.0, 0.9 + float(index) * 0.03)))
	_tactics.call(&"step")
	var bad := 0
	if _granted(bodies) != 3:
		push_error("без опасности ближних не 3")
		bad += 1
	_tactics.call(&"set_danger", 0.3)
	_tactics.call(&"step")
	if _granted(bodies) != 3:
		push_error("быстрая перезарядка подняла лимит ближних")
		bad += 1
	_tactics.call(&"set_danger", 1.0)
	_tactics.call(&"step")
	if _granted(bodies) != 5:
		push_error("долгая перезарядка не дала 5 ближних")
		bad += 1
	var weapon := Node.new()
	weapon.add_to_group(&"weapon")
	weapon.set_meta(&"reload_danger", 1.0)
	root.add_child(weapon)
	_tactics.call(&"set_danger", -1.0)
	_tactics.call(&"step")
	if _granted(bodies) != 5:
		push_error("оружие с долгой перезарядкой не подняло ближних до 5")
		bad += 1
	weapon.set_meta(&"reload_danger", 0.0)
	_tactics.call(&"step")
	if _granted(bodies) != 3:
		push_error("спокойное оружие оставило лишних ближних")
		bad += 1
	weapon.free()
	_drop(bodies)
	_tactics.call(&"set_danger", 0.0)
	return bad


func _shooters() -> int:
	_player.global_position = Vector3.ZERO
	var bodies: Array[Node3D] = []
	for index: int in 4:
		bodies.append(_actor(&"shooter", Vector3(0.0, 0.0, 7.0 + float(index))))
	_tactics.call(&"set_danger", 0.0)
	_tactics.call(&"step")
	var bad := 0
	if _shots(bodies) != 3 or bool(_tactics.call(&"allow_shot", bodies[3])):
		push_error("стрелков больше трёх")
		bad += 1
	_tactics.call(&"set_danger", 1.0)
	_tactics.call(&"step")
	if _shots(bodies) != 3 or bool(_tactics.call(&"allow_shot", bodies[3])):
		push_error("долгая перезарядка подняла лимит стрелков")
		bad += 1
	_drop(bodies)
	_tactics.call(&"set_danger", 0.0)
	return bad


func _roles() -> int:
	_player.global_position = Vector3.ZERO
	var bad := 0
	if Config.TACTIC_ROLES.get(&"heavy", &"") != &"fire":
		push_error("тяжёлый не fire")
		bad += 1
	if Config.TACTIC_ROLES.get(&"elite", &"") != &"fire":
		push_error("ветеран не fire")
		bad += 1
	if Config.TACTIC_ROLES.get(&"officer", &"") != &"support":
		push_error("офицер не support")
		bad += 1
	if Config.TACTIC_ROLES.get(&"shield", &"") != &"tank":
		push_error("щит не tank")
		bad += 1
	var heavy := _actor(&"heavy", Vector3(0.0, 0.0, 12.0))
	_tactics.call(&"step")
	if not bool(_tactics.call(&"allow_shot", heavy)):
		push_error("тяжёлый без жетона shot")
		bad += 1
	if bool(_tactics.call(&"allow_melee", heavy)):
		push_error("тяжёлый взял melee")
		bad += 1
	_drop([heavy])
	var elite := _actor(&"elite", Vector3(0.0, 0.0, 12.0))
	_tactics.call(&"step")
	if not bool(_tactics.call(&"allow_shot", elite)):
		push_error("ветеран без жетона shot")
		bad += 1
	_drop([elite])
	var shield := _actor(&"shield", Vector3(0.0, 0.0, 4.0))
	_tactics.call(&"step")
	if not bool(_tactics.call(&"allow_shot", shield)):
		push_error("щит без жетона shot")
		bad += 1
	if not bool(_tactics.call(&"allow_melee", shield)):
		push_error("щит без жетона melee")
		bad += 1
	_drop([shield])
	var officer := _actor(&"officer", Vector3(0.0, 0.0, 12.0))
	_tactics.call(&"step")
	if bool(_tactics.call(&"allow_shot", officer)):
		push_error("офицер взял жетон shot")
		bad += 1
	if bool(_tactics.call(&"allow_melee", officer)):
		push_error("офицер взял melee")
		bad += 1
	_drop([officer])
	return bad


func _combo() -> int:
	_player.global_position = Vector3.ZERO
	var shield := _actor(&"shield", Vector3(0.0, 0.0, 3.0))
	var shooter := _actor(&"shooter", Vector3(0.0, 0.0, 9.0))
	_tactics.call(&"step")
	var shield_goal: Variant = _tactics.call(&"goal", shield)
	var shooter_goal: Variant = _tactics.call(&"goal", shooter)
	if not (shield_goal is Vector3) or not (shooter_goal is Vector3):
		push_error("связка щита не выдала точки")
		_drop([shield, shooter])
		return 1
	shield.global_position = shield_goal
	shooter.global_position = shooter_goal
	var bad := 0
	var player_at := _player.global_position
	if shooter.global_position.distance_to(player_at) <= shield.global_position.distance_to(
		player_at
	):
		push_error("стрелок не за щитом")
		bad += 1
	var gap := shield.global_position.distance_to(shooter.global_position)
	if gap < 0.5 or gap > 2.0:
		push_error("щель щита %.2f" % gap)
		bad += 1
	if _lateral(player_at, shield.global_position, shooter.global_position) > 0.5:
		push_error("щит сошёл с линии")
		bad += 1
	_drop([shield, shooter])
	return bad


## Было: личный A* (path_of берёт клетку после открытия, stamps соседей не трогать).
## Стало: общая карта, rebuild при cover_gone, клетка снова с конечной дистанцией.
## Причина: G7 заменил личный поиск полем nav_field.
func _paths() -> int:
	_player.global_position = Vector3(0.0, 0.0, 8.0)
	var lead := _actor(&"runner", Vector3.ZERO)
	_tactics.call(&"block_at", Vector3(0.0, 0.0, 4.0))
	_tactics.call(&"step")
	var nav: Variant = _tactics.call(&"nav_field")
	var bad := 0
	if nav == null:
		push_error("нет карты пути")
		_tactics.call(&"unregister_body", lead)
		lead.free()
		return 1
	if float(nav.dist_at(Vector3(0.0, 0.0, 4.0))) < Config.NAV_INF * 0.5:
		push_error("поле прошло сквозь закрытую клетку")
		bad += 1
	var before: int = int(nav.rebuilt)
	_tactics.call(&"cover_gone", Vector3(0.0, 0.0, 4.0))
	_tactics.call(&"step")
	if int(nav.rebuilt) <= before:
		push_error("разрушение укрытия не пересчитало карту")
		bad += 1
	if float(nav.dist_at(Vector3(0.0, 0.0, 4.0))) >= Config.NAV_INF * 0.5:
		push_error("после открытия клетка не в поле")
		bad += 1
	_tactics.call(&"unregister_body", lead)
	lead.free()
	return bad


func _prepare_wall() -> void:
	_player.global_position = Vector3(0.0, 0.0, 8.0)
	_los_body = _actor(&"shooter", Vector3(0.0, 0.0, 0.0))
	_tactics.call(&"set_danger", 0.0)
	_tactics.call(&"step")
	if (
		not bool(_tactics.call(&"allow_shot", _los_body))
		or not Steer.sees(_los_body, _player.global_position)
	):
		push_error("чистый створ не виден")
		_bad += 1
	_wall = StaticBody3D.new()
	_wall.collision_layer = Config.LAYER_WORLD
	_wall.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 3.0, 0.8)
	shape.shape = box
	_wall.add_child(shape)
	_wall.position = Vector3(0.0, 1.2, 4.0)
	root.add_child(_wall)


func _sight() -> int:
	if _los_body == null or not is_instance_valid(_los_body):
		return 1
	var seen := Steer.sees(_los_body, _player.global_position)
	var allowed := bool(_tactics.call(&"allow_shot", _los_body))
	if seen or allowed:
		push_error("выстрел сквозь стену")
		return 1
	return 0


func _finish() -> void:
	print("TACTICS bad=%d" % _bad)
	if _wall != null:
		_wall.free()
	if _los_body != null and is_instance_valid(_los_body):
		_tactics.call(&"unregister_body", _los_body)
		_los_body.free()
	if _player != null:
		_player.free()
	if _tactics != null:
		_tactics.free()
	if _bad > 0:
		push_error("тактика разошлась с правилами")
		quit(1)
		return
	print("TACTICS_EXIT 0")
	quit(0)


func _actor(kind: StringName, at: Vector3) -> Node3D:
	var body := Node3D.new()
	body.set_meta(&"kind", kind)
	body.set_meta(&"hp", 1)
	root.add_child(body)
	body.global_position = at
	_tactics.call(&"register_body", body)
	return body


func _drop(bodies: Array) -> void:
	for body: Variant in bodies:
		if body == null or not is_instance_valid(body):
			continue
		_tactics.call(&"unregister_body", body)
		(body as Node).free()


func _granted(bodies: Array[Node3D]) -> int:
	var count := 0
	for body: Node3D in bodies:
		if bool(_tactics.call(&"allow_melee", body)):
			count += 1
	return count


func _shots(bodies: Array[Node3D]) -> int:
	var count := 0
	for body: Node3D in bodies:
		if bool(_tactics.call(&"allow_shot", body)):
			count += 1
	return count


func _lateral(player: Vector3, shield: Vector3, shooter: Vector3) -> float:
	var segment := shooter - player
	segment.y = 0.0
	var to_shield := shield - player
	to_shield.y = 0.0
	if segment.length_squared() < 0.0001:
		return 99.0
	var along := clampf(to_shield.dot(segment) / segment.length_squared(), 0.0, 1.0)
	var closest := player + segment * along
	var gap := shield - closest
	gap.y = 0.0
	return gap.length()
