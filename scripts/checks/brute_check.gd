## Один ящик не прячет игрока. Стена и два ящика прячут. Громила издалека берёт таран.
## Док: docs/DESIGN_BIBLE.md › Как системы встречаются в одной комнате. Проверка, в игру не входит
## Путеводитель: docs/CODE_GUIDE.md.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Steer := preload("res://scripts/actors/steer.gd")
const ShooterScript := preload("res://scripts/actors/enemy_shooter.gd")
const BossScript := preload("res://scripts/actors/boss.gd")
const PlayerScript := preload("res://scripts/actors/player.gd")


func _process(_delta: float) -> bool:
	var bad := 0
	bad += _one_cover()
	bad += _two_covers()
	bad += _wall()
	bad += _charge()
	bad += _no_ram()
	print("BRUTE bad=%d" % bad)
	if bad > 0:
		push_error("зрение или таран разошлись")
		quit(1)
		return true
	print("BRUTE_EXIT 0")
	quit(0)
	return true


func _one_cover() -> int:
	var watcher := _watcher(Vector3(0.0, 0.0, 0.0))
	_box(Vector3(0.0, 1.0, 4.0), Config.LAYER_COVER)
	if not Steer.sees(watcher, Vector3(0.0, 0.0, 8.0)):
		return _bad("один ящик закрыл обзор")
	return 0


func _two_covers() -> int:
	_clear()
	var watcher := _watcher(Vector3(0.0, 0.0, 0.0))
	_box(Vector3(0.0, 1.0, 3.0), Config.LAYER_COVER)
	_box(Vector3(0.0, 1.0, 5.5), Config.LAYER_COVER)
	if Steer.sees(watcher, Vector3(0.0, 0.0, 8.0)):
		return _bad("два ящика не закрыли обзор")
	return 0


func _wall() -> int:
	_clear()
	var watcher := _watcher(Vector3(0.0, 0.0, 0.0))
	_box(Vector3(0.0, 1.0, 4.0), Config.LAYER_WORLD)
	if Steer.sees(watcher, Vector3(0.0, 0.0, 8.0)):
		return _bad("стена арены стала прозрачной")
	return 0


func _charge() -> int:
	_clear()
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.position = Vector3(0.0, 0.0, 13.0)
	root.add_child(player)
	player.set_physics_process(false)
	var boss := CharacterBody3D.new()
	boss.set_script(BossScript)
	boss.set(&"behavior", &"stock")
	boss.set(&"hp", Config.BOSS_HP)
	boss.position = Vector3.ZERO
	root.add_child(boss)
	boss.set_physics_process(false)
	boss.call(&"_begin", player)
	if StringName(boss.get(&"_attack")) != &"charge":
		return _bad("громила вдали не взял таран")
	return 0


func _no_ram() -> int:
	_clear()
	var walker := _watcher(Vector3(0.0, 0.0, 0.0))
	_box(Vector3(0.0, 1.0, 2.2), Config.LAYER_WORLD)
	var dest := Steer.move_target(walker, Vector3(0.0, 0.0, 8.0))
	print("BRUTE ram_wall z=%.2f" % dest.z)
	if dest.z > 0.55:
		return _bad("шаг в капитальную стену")
	_clear()
	walker = _watcher(Vector3(0.0, 0.0, 0.0))
	_box(Vector3(0.0, 1.0, 2.2), Config.LAYER_WINDOW)
	dest = Steer.move_target(walker, Vector3(0.0, 0.0, 8.0))
	print("BRUTE ram_window z=%.2f" % dest.z)
	if dest.z > 0.55:
		return _bad("шаг в окно")
	return 0


func _watcher(at: Vector3) -> Node3D:
	var body := CharacterBody3D.new()
	body.set_script(ShooterScript)
	body.set(&"fire_interval", 1.0)
	body.set(&"hp", 20)
	body.position = at
	root.add_child(body)
	body.set_physics_process(false)
	return body


func _box(at: Vector3, layer: int) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var shape_node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 2.0, 0.6)
	shape_node.shape = box
	body.add_child(shape_node)
	body.position = at
	root.add_child(body)


func _clear() -> void:
	for child in root.get_children():
		child.free()


func _bad(text: String) -> int:
	push_error(text)
	return 1
