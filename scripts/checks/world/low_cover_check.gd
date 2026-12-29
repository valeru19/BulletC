## Низкие укрытия: пуля поверх своего ящика, защита вблизи, высокое и бочка, fade, кэш постов.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/config.gd, scripts/world/cover/cover.gd, scripts/combat/bullet.gd, scripts/world/cover/cover_fade.gd, scripts/world/cover/cover_kit.gd, scripts/world/tactics/tactics.gd.
## Док: docs/IMPLEMENTED.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает cover.gd.
const CoverScript := preload("res://scripts/world/cover/cover.gd")
## Подключает bullet.gd.
const BulletScript := preload("res://scripts/combat/bullet.gd")
## Подключает cover_fade.gd.
const FadeScript := preload("res://scripts/world/cover/cover_fade.gd")
## Подключает cover_kit.gd.
const CoverKit := preload("res://scripts/world/cover/cover_kit.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")

## Шаг прогона.
var _phase := 0
## Собранный мир.
var _world: Node3D
## Служебное поле стенда проверки.
var _fade: Node
## Служебное поле стенда проверки.
var _cam: Camera3D
## Тактика стенда.
var _tactics: Node
## Число ошибок.
var _bad := 0


class Probe extends CharacterBody3D:
	var taken: int = 0
	var hp: int = 100

	## Копит урон в taken и снимает hp.
	func take_damage(amount: int, _src: String = "") -> void:
		taken += amount
		hp -= amount

	## Тот же учёт урона, что take_damage, для вызова hurt.
	func hurt(amount: int, _kind: StringName, _dir: Vector3, _head: bool = false) -> void:
		taken += amount
		hp -= amount

	## Пустой обработчик тряски прицела: пуля может его вызвать.
	func add_aim_shake(_amount: float = 0.0) -> void:
		pass


## Кадр 0 собирает мир, тактику, fade и камеру; кадр 1 гоняет случаи низкого укрытия.
func _process(_delta: float) -> bool:
	if _phase == 0:
		_world = Node3D.new()
		root.add_child(_world)
		_tactics = Node.new()
		_tactics.set_script(TacticsScript)
		_world.add_child(_tactics)
		_tactics.call(&"bind", {"radius": 24, "blocked": {}})
		_fade = Node.new()
		_fade.set_script(FadeScript)
		_world.add_child(_fade)
		_cam = Camera3D.new()
		_cam.add_to_group(&"camera")
		_world.add_child(_cam)
		_phase = 1
		return false
	if _phase == 1:
		_bad += _player_over_own()
		_bad += _protect_player()
		_bad += _player_far()
		_bad += _enemy_over_own()
		_bad += _protect_enemy()
		_bad += _high_always()
		_bad += _barrel_always()
		_bad += _empty_plate()
		_bad += _fade_low()
		_bad += _posts_cache()
		print("LOW_COVER bad=%d" % _bad)
		if _bad != 0:
			quit(1)
			return true
		print("LOW_COVER_EXIT 0")
		quit(0)
		return true
	return true


## Пуля игрока с ближней стороны низкого ящика прочность ящика не снимает.
func _player_over_own() -> int:
	var cover := _wood(Vector3(0.0, 0.0, 0.0))
	var hp0 := int(cover.get(&"hp"))
	_shoot(Vector3(0.0, Config.BULLET_HEIGHT, -1.0), Vector3(0.0, 0.0, 1.0), true, 20)
	var hp1 := int(cover.get(&"hp")) if is_instance_valid(cover) else 0
	print("LOW_COVER over_own hp %d→%d" % [hp0, hp1])
	_wipe()
	if hp1 != hp0:
		return _fail("пуля у своего ящика задела укрытие")
	return 0


## Игрок в 1 м за низким ящиком урона не получает, ящик прочность теряет.
func _protect_player() -> int:
	var cover := _wood(Vector3(0.0, 0.0, 0.0))
	var hp0 := int(cover.get(&"hp"))
	var player := _probe(Vector3(0.0, 0.8, -1.0), true)
	_shoot(Vector3(0.0, Config.BULLET_HEIGHT, 10.0), Vector3(0.0, 0.0, -1.0), false, 20)
	var hp1 := int(cover.get(&"hp")) if is_instance_valid(cover) else 0
	print("LOW_COVER protect_player taken=%d cover %d→%d" % [player.taken, hp0, hp1])
	var taken: int = player.taken
	_wipe()
	if taken != 0:
		return _fail("игрок за ящиком получил урон")
	if hp1 >= hp0:
		return _fail("укрытие не приняло удар")
	return 0


## Игрок в 2 м за низким ящиком урон получает: защита дальше LOW_COVER_REACH не держит.
func _player_far() -> int:
	var cover := _wood(Vector3(0.0, 0.0, 0.0))
	var player := _probe(Vector3(0.0, 0.8, -2.0), true)
	_shoot(Vector3(0.0, Config.BULLET_HEIGHT, 10.0), Vector3(0.0, 0.0, -1.0), false, 20)
	print("LOW_COVER far_player taken=%d" % player.taken)
	var taken: int = player.taken
	_wipe()
	if taken <= 0:
		return _fail("с 2 м защита не пропала")
	return 0


## Пуля врага с ближней стороны низкого ящика прочность ящика не снимает.
func _enemy_over_own() -> int:
	var cover := _wood(Vector3(0.0, 0.0, 0.0))
	var hp0 := int(cover.get(&"hp"))
	_shoot(Vector3(0.0, Config.BULLET_HEIGHT, 1.0), Vector3(0.0, 0.0, -1.0), false, 20)
	var hp1 := int(cover.get(&"hp")) if is_instance_valid(cover) else 0
	print("LOW_COVER enemy_over hp %d→%d" % [hp0, hp1])
	_wipe()
	if hp1 != hp0:
		return _fail("пуля врага у своего ящика задела укрытие")
	return 0


## Враг в 1 м за низким ящиком урона не получает, ящик прочность теряет.
func _protect_enemy() -> int:
	var cover := _wood(Vector3(0.0, 0.0, 0.0))
	var hp0 := int(cover.get(&"hp"))
	var enemy := _probe(Vector3(0.0, 0.8, 1.0), false)
	_shoot(Vector3(0.0, Config.BULLET_HEIGHT, -10.0), Vector3(0.0, 0.0, 1.0), true, 20)
	var hp1 := int(cover.get(&"hp")) if is_instance_valid(cover) else 0
	print("LOW_COVER protect_enemy taken=%d cover %d→%d" % [enemy.taken, hp0, hp1])
	var taken: int = enemy.taken
	_wipe()
	if taken != 0:
		return _fail("враг за ящиком получил урон")
	if hp1 >= hp0:
		return _fail("укрытие не приняло удар по врагу")
	return 0


## Высокое металлическое укрытие останавливает пулю даже если игрок в 2,5 м.
func _high_always() -> int:
	var cover := _metal(Vector3(0.0, 0.0, 0.0))
	var hp0 := int(cover.get(&"hp"))
	var player := _probe(Vector3(0.0, 0.8, -2.5), true)
	_shoot(Vector3(0.0, Config.BULLET_HEIGHT, 8.0), Vector3(0.0, 0.0, -1.0), false, 20)
	var hp1 := int(cover.get(&"hp")) if is_instance_valid(cover) else 0
	print("LOW_COVER high taken=%d cover %d→%d" % [player.taken, hp0, hp1])
	var taken: int = player.taken
	_wipe()
	if taken != 0:
		return _fail("высокое укрытие пропустило пулю")
	if hp1 >= hp0:
		return _fail("высокое укрытие не приняло удар")
	return 0


## Бочка от попадания пули уходит из сцены.
func _barrel_always() -> int:
	var cover := _barrel(Vector3(0.0, 0.0, 0.0))
	_shoot(Vector3(0.0, Config.BULLET_HEIGHT, -1.0), Vector3(0.0, 0.0, 1.0), true, 20)
	var gone := not is_instance_valid(cover) or cover.is_queued_for_deletion()
	print("LOW_COVER barrel gone=%s" % str(gone))
	_wipe()
	if not gone:
		return _fail("бочка не взорвалась")
	return 0


## Пуля игрока в пустое низкое укрытие с 8 м прочность снимает.
func _empty_plate() -> int:
	var cover := _wood(Vector3(0.0, 0.0, 0.0))
	var hp0 := int(cover.get(&"hp"))
	_shoot(Vector3(0.0, Config.BULLET_HEIGHT, -8.0), Vector3(0.0, 0.0, 1.0), true, 20)
	var hp1 := int(cover.get(&"hp")) if is_instance_valid(cover) else 0
	print("LOW_COVER empty %d→%d" % [hp0, hp1])
	_wipe()
	if hp1 >= hp0:
		return _fail("пустая плита не приняла удар")
	return 0


## Низкий ящик и лафет fade не включают; высокое укрытие и стена включают.
func _fade_low() -> int:
	var player := _probe(Vector3(0.0, 0.8, 0.0), true)
	_cam.global_position = player.global_position + Config.camera_offset_at(Config.CAMERA_DISTANCE)
	_cam.look_at(player.global_position, Vector3.UP)
	var mid := (_cam.global_position + player.global_position) * 0.5
	var low := _wood(Vector3(mid.x, 0.0, mid.z))
	_fade.call(&"scan_now")
	var low_on := bool(low.get_meta(&"fade_on", false))
	print("LOW_COVER fade_low on=%s" % str(low_on))
	if low_on:
		_wipe()
		return _fail("низкий ящик в прозрачности")
	low.free()
	CoverKit.place(_world, Vector3(mid.x, 0.0, mid.z), {"material_id": &"wood"}, &"carriage")
	_fade.call(&"scan_now")
	var carriage_on := false
	for node in get_nodes_in_group(&"covers"):
		if bool(node.get_meta(&"fade_on", false)):
			carriage_on = true
	print("LOW_COVER fade_carriage on=%s" % str(carriage_on))
	if carriage_on:
		_wipe()
		return _fail("лафет в прозрачности")
	_clear_covers()
	var high := _box(mid, Vector3(6.0, 2.4, 6.0), Config.LAYER_COVER, &"covers")
	_fade.call(&"scan_now")
	var high_on := bool(high.get_meta(&"fade_on", false))
	print("LOW_COVER fade_high on=%s" % str(high_on))
	high.free()
	if not high_on:
		_wipe()
		return _fail("высокое укрытие не прозрачнеет")
	var wall := _box(mid, Vector3(8.0, 8.0, 0.6), Config.LAYER_WORLD, &"arena_shell")
	_fade.call(&"scan_now")
	var wall_on := bool(wall.get_meta(&"fade_on", false))
	print("LOW_COVER fade_wall on=%s" % str(wall_on))
	wall.free()
	_wipe()
	if not wall_on:
		return _fail("стена не прозрачнеет")
	return 0


## После rebuild_low_posts есть пост не дальше LOW_COVER_REACH от низкого ящика.
func _posts_cache() -> int:
	_wipe()
	var cover := _wood(Vector3(0.0, 0.0, 10.0))
	_tactics.call(&"rebuild_low_posts")
	var posts: Array = _tactics.call(&"low_posts")
	var near := 0
	for post: Variant in posts:
		if post is Vector3:
			var p: Vector3 = post
			var xz := Vector2(p.x - cover.global_position.x, p.z - cover.global_position.z).length()
			if xz <= Config.LOW_COVER_REACH + 0.05:
				near += 1
	print("LOW_COVER posts=%d near=%d" % [posts.size(), near])
	_wipe()
	if posts.is_empty() or near == 0:
		return _fail("кэш постов за низким укрытием пуст")
	return 0


## Запускает пулю и крутит _fly до 80 шагов или пока пуля не потрачена.
func _shoot(origin: Vector3, dir: Vector3, from_player: bool, dmg: int) -> void:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	_world.add_child(bullet)
	bullet.call(&"launch", dir.normalized(), origin, false, dmg, from_player, 40.0)
	for _i: int in 80:
		if not is_instance_valid(bullet) or bool(bullet.get(&"_spent")):
			break
		bullet.call(&"_fly", 0.016)
	if is_instance_valid(bullet):
		bullet.free()


## Низкое деревянное укрытие высотой LOW_COVER_HEIGHT.
func _wood(place: Vector3) -> Node:
	var cover := StaticBody3D.new()
	cover.set_script(CoverScript)
	cover.set(&"material_id", &"wood")
	cover.set(&"ap_pierces", true)
	cover.set(&"hp", Config.WOOD_HP)
	cover.set(&"_max_hp", Config.WOOD_HP)
	cover.set(&"box_height", Config.LOW_COVER_HEIGHT)
	cover.position = Vector3(place.x, Config.LOW_COVER_HEIGHT * 0.5, place.z)
	_world.add_child(cover)
	return cover


## Высокое металлическое укрытие обычного размера ящика.
func _metal(place: Vector3) -> Node:
	var cover := StaticBody3D.new()
	cover.set_script(CoverScript)
	cover.set(&"material_id", &"metal")
	cover.set(&"ap_pierces", false)
	cover.set(&"hp", Config.METAL_HP)
	cover.set(&"_max_hp", Config.METAL_HP)
	cover.position = Vector3(place.x, Config.COVER_BOX_SIZE.y * 0.5, place.z)
	_world.add_child(cover)
	return cover


## Взрывная бочка.
func _barrel(place: Vector3) -> Node:
	var cover := StaticBody3D.new()
	cover.set_script(CoverScript)
	cover.set(&"material_id", &"barrel")
	cover.set(&"is_column", true)
	cover.set(&"explosive", true)
	cover.set(&"hp", Config.BARREL_HP)
	cover.set(&"_max_hp", Config.BARREL_HP)
	cover.position = Vector3(place.x, Config.BARREL_HEIGHT * 0.5, place.z)
	_world.add_child(cover)
	return cover


## Зонд-сфера игрока или врага в точке.
func _probe(place: Vector3, as_player: bool) -> Probe:
	var probe := Probe.new()
	probe.collision_layer = Config.LAYER_PLAYER if as_player else Config.LAYER_ENEMY
	probe.collision_mask = 0
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.35
	shape.shape = sphere
	probe.add_child(shape)
	if as_player:
		probe.add_to_group(&"player")
	else:
		probe.add_to_group(&"enemies")
	probe.position = place
	_world.add_child(probe)
	return probe


## Ящик коллизии заданного размера, слоя и группы.
func _box(place: Vector3, size: Vector3, layer: int, group: StringName) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.add_to_group(group)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = place
	_world.add_child(body)
	return body


## Удаляет узлы группы covers.
func _clear_covers() -> void:
	for node in get_nodes_in_group(&"covers"):
		if is_instance_valid(node):
			node.free()


## Удаляет укрытия, игрока кроме камеры и врагов.
func _wipe() -> void:
	for node in get_nodes_in_group(&"covers"):
		if is_instance_valid(node):
			node.free()
	for node in get_nodes_in_group(&"player"):
		if is_instance_valid(node) and node != _cam:
			node.free()
	for node in get_nodes_in_group(&"enemies"):
		if is_instance_valid(node):
			node.free()


## Пишет причину в журнал ошибок и возвращает 1.
func _fail(text: String) -> int:
	push_error(text)
	return 1
