## Патроны с трупа, подсказка удара, масштаб объектов и состав ящика зачистки.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, weapon.gd, binds.gd, ctx_stub.gd, room_fill.gd, flow.gd, layout.gd.
## Док: docs/BALANCE.md › Одна комната.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает weapon.gd (ствол в руках).
const WeaponScript := preload("res://scripts/combat/weapons/weapon.gd")
## Подключает binds.gd.
const Binds := preload("res://scripts/runtime/binds.gd")
## Подключает ctx_stub.gd.
const CtxStub := preload("res://scripts/checks/runtime/ctx_stub.gd")
## Подключает room_fill.gd.
const RoomFill := preload("res://scripts/world/room/room_fill.gd")
## Подключает flow.gd.
const FlowScript := preload("res://scripts/runtime/flow.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")


## Гоняет вилки добычи, броски, подсказку, дроп с трупа, масштаб, ящик и шанс ствола.
func _process(_delta: float) -> bool:
	var bad := 0
	bad += _old_loot_calls()
	bad += _spans()
	bad += _rolls()
	bad += _hint()
	bad += _kill_drop()
	bad += _fmj_only()
	bad += _floor_scale()
	bad += _crate()
	bad += _gun_chance()
	print("DROP bad=%d" % bad)
	if bad > 0:
		push_error("добыча или подсказка разошлись")
		quit(1)
		return true
	print("DROP_EXIT 0")
	quit(0)
	return true


## Диапазоны ammo_span растут от роя к тяжёлому и совпадают с каталогом; RESOURCE_DROP_MULT равен 1.
func _spans() -> int:
	var swarm := Config.ammo_span(&"swarm")
	var runner := Config.ammo_span(&"runner")
	var shooter := Config.ammo_span(&"shooter")
	var heavy := Config.ammo_span(&"heavy")
	var boss := Config.ammo_span(&"boss_2")
	if swarm == runner or runner == shooter or shooter == heavy or heavy == boss:
		return _bad("диапазоны добычи совпали")
	if swarm.y >= runner.x or shooter.x <= runner.y or heavy.x <= shooter.y:
		return _bad("диапазоны не растут от роя к стрелку и тяжёлому")
	if swarm != Vector2i(5, 8) or runner != Vector2i(9, 14):
		return _bad("вилки роя или налётчика не каталог J-fix1")
	if shooter != Vector2i(16, 25) or heavy != Vector2i(26, 37):
		return _bad("вилки стрелка или тяжёлого не каталог J-fix1")
	if Config.ammo_mean(&"runner") < 9:
		return _bad("с налётчика по-прежнему крохи")
	if absf(Config.RESOURCE_DROP_MULT - 1.0) > 0.0001:
		return _bad("живой дроп всё ещё режет скрытый множитель")
	return 0


## 24 броска roll_ammo на вид попадают в ammo_span этого вида.
func _rolls() -> int:
	for kind: StringName in [
		&"swarm",
		&"runner",
		&"shooter",
		&"sniper",
		&"heavy",
		&"elite",
		&"boss_0",
		&"courier",
	]:
		var span := Config.ammo_span(kind)
		for _i: int in 24:
			var rolled := Config.roll_ammo(kind, 0)
			if rolled < span.x or rolled > span.y:
				return _bad("выпало %d вне %s" % [rolled, kind])
	return 0


## Подсказка ствола содержит слова про рукопашный удар и гранату.
func _hint() -> int:
	Binds.register()
	var weapon := Node.new()
	weapon.set_script(WeaponScript)
	root.add_child(weapon)
	weapon.set_physics_process(false)
	var hint := String(weapon.call(&"hud_hint"))
	var low := hint.to_lower()
	if not low.contains("рукопаш") or not low.contains("гранат"):
		return _bad("подсказка не говорит про удар и гранату")
	return 0


## После drop_kill_ammo в группе pickups есть хотя бы один предмет.
func _kill_drop() -> int:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var ctx := CtxStub.with_loot(world)
	var bag: RefCounted = ctx.loot
	bag.drop_kill_ammo(Vector3.ZERO, null)
	var n := world.get_tree().get_nodes_in_group(&"pickups").size()
	if n <= 0:
		return _bad("после смерти нет патронов")
	print("DROP kill_pickups=%d" % n)
	return 0


## Обычный труп кладёт FMJ или гильзы, не спецкоробку.
func _fmj_only() -> int:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var ctx := CtxStub.with_loot(world)
	var bag: RefCounted = ctx.loot
	bag.drop_kill_ammo(Vector3.ZERO, null)
	for node: Node in world.get_tree().get_nodes_in_group(&"pickups"):
		var kind := StringName(node.get("kind"))
		if kind == &"box" or kind == &"grenade":
			world.free()
			return _bad("обычный труп уронил спецпатроны")
		if kind != &"ammo" and kind != &"shell" and kind != &"heal":
			world.free()
			return _bad("с трупа странный вид %s" % kind)
	world.free()
	return 0


## Двор множит дроп ×2,2, склад оставляет диапазон каталога.
func _floor_scale() -> int:
	if Config.scale_loot(10, 0) != 10:
		return _bad("склад дроп не ×1,0")
	if Config.scale_loot(10, 1) != 15:
		return _bad("цех дроп не ×1,5")
	if Config.scale_loot(10, 2) != 22:
		return _bad("двор дроп не ×2,2")
	var span := Config.ammo_span(&"runner")
	for _i: int in 16:
		var yard := Config.roll_ammo(&"runner", 2)
		var low := Config.scale_loot(span.x, 2)
		var high := Config.scale_loot(span.y, 2)
		if yard < low or yard > high:
			return _bad("дроп двора %d вне %d–%d" % [yard, low, high])
	return 0


## В игровых скриптах нет старых has_method-адресов добычи.
func _old_loot_calls() -> int:
	var needles := PackedStringArray([
		"has_method(&\"drop_kill_ammo\")",
		"has_method(&\"drop_special_box\")",
		"has_method(&\"spawn_floor_gun\")",
		"has_method(&\"spawn_pickup\")",
	])
	var hits := _scan_dir("res://scripts", needles)
	if hits > 0:
		return _bad("старый адрес добычи: %d" % hits)
	return 0


## Считает вхождения needles в .gd вне папки проверок.
func _scan_dir(path: String, needles: PackedStringArray) -> int:
	var hits := 0
	var dir := DirAccess.open(path)
	if dir == null:
		return 0
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var child := path.path_join(name)
		if dir.current_is_dir():
			if name != "checks":
				hits += _scan_dir(child, needles)
		elif name.ends_with(".gd"):
			var body := FileAccess.get_file_as_string(child)
			for needle: String in needles:
				if body.contains(needle):
					hits += 1
		name = dir.get_next()
	return hits


## Ящик зачистки: 5–6 рядов, награды, остаток в flow, без первитина.
func _crate() -> int:
	var world := Node3D.new()
	root.add_child(world)
	var fill := RoomFill.new()
	fill.setup(world)
	var weapon := Node.new()
	weapon.set_script(WeaponScript)
	world.add_child(weapon)
	weapon.call(&"reset_slots")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var rows: Array = fill.call(&"_reward_rows", rng)
	if rows.size() < 5 or rows.size() > 6:
		return _bad("ящик зачистки не 5–6 рядов")
	if int((rows[0] as Dictionary).get("amount", 0)) != Config.REWARD_AP:
		return _bad("ящик без 50 бронебойных")
	if int((rows[1] as Dictionary).get("amount", 0)) != Config.REWARD_FIRE:
		return _bad("ящик без 40 зажигательных")
	if StringName((rows[2] as Dictionary).get("id", &"")) != &"armor":
		return _bad("ящик без полного жилета")
	if StringName((rows[3] as Dictionary).get("id", &"")) != &"kit":
		return _bad("ящик без аптечки")
	var fifth := StringName((rows[4] as Dictionary).get("id", &""))
	if fifth != &"attachment" and fifth != &"ammo":
		return _bad("ящик без обвеса и без патронов вместо него")
	if rows.size() == 6:
		var last := StringName((rows[5] as Dictionary).get("id", &""))
		if last != &"gun":
			return _bad("шестой ряд не ствол")
	for row: Dictionary in rows:
		if StringName(row.get("id", &"")) == &"stim":
			return _bad("ящик всё ещё кладёт первитин")
	if not Layout.fights(Layout.ROOM_COMBAT):
		return _bad("боевое помещение не бой")
	var flow := Node.new()
	flow.set_script(FlowScript)
	root.add_child(flow)
	flow.set(&"floor_index", 0)
	flow.set(&"node_id", 2)
	flow.call(&"set_crate_rows", rows)
	if (flow.call(&"crate_rows") as Array).size() != rows.size():
		return _bad("остаток ящика не сохранился")
	var sliced: Array = (rows as Array).duplicate()
	sliced.remove_at(0)
	flow.call(&"set_crate_rows", sliced)
	if (flow.call(&"crate_rows") as Array).size() != rows.size() - 1:
		return _bad("повторный забор не оставил ряды")
	flow.call(&"mark_reward")
	if not bool(flow.call(&"reward_taken")):
		return _bad("пустой ящик не помечен")
	if not (flow.call(&"crate_rows") as Array).is_empty():
		return _bad("забранный ящик оставил ряды")
	return 0


## GUN_OFFER_CHANCE совпадает с ожидаемым шансом ствола с пола.
func _gun_chance() -> int:
	if not is_equal_approx(Config.GUN_OFFER_CHANCE, 0.85):
		return _bad("шанс ствола с пола не 85%")
	return 0


## Печатает ошибку и возвращает 1.
func _bad(text: String) -> int:
	push_error(text)
	return 1
