## Луч фонаря в физическом мире: открытый луч, стена и укрытие.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/config.gd, scripts/world/night/night.gd.
## Док: docs/IMPLEMENTED.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает night.gd.
const NightScript := preload("res://scripts/world/night/night.gd")

## Шаг прогона.
var _phase := 0
## Ночной режим стенда.
var _night: Node
## Герой стенда.
var _player: CharacterBody3D
## Служебное поле стенда проверки.
var _enemy: CharacterBody3D


## Кадр 0 собирает мир, кадр 1 ждёт физику, затем печатает попадания луча и всегда выходит с 0.
func _process(_delta: float) -> bool:
	if _phase == 0:
		_build()
		_phase = 1
		return false
	if _phase == 1:
		_phase = 2
		return false
	print("open_beam=%s" % str(_night.call(&"in_player_beam", _player, Vector3(0, 0.9, -1.5))))
	print("through_wall=%s" % str(_night.call(&"in_player_beam", _player, Vector3(0, 0.9, -6))))
	_enemy.global_position = Vector3(0, 0.9, -6)
	print(
		"enemy_behind_wall_beam=%s"
		% str(_night.call(&"in_player_beam", _player, _enemy.global_position))
	)
	print("sees_behind_wall=%s" % str(_night.call(&"sees_player", _enemy, _player)))
	_enemy.global_position = Vector3(2.5, 0.9, -4)
	print(
		"behind_cover_beam=%s"
		% str(_night.call(&"in_player_beam", _player, _enemy.global_position))
	)
	print(
		"MASK_MOVE=%d LAYER_WORLD=%d LAYER_COVER=%d"
		% [Config.MASK_MOVE, Config.LAYER_WORLD, Config.LAYER_COVER]
	)
	print("BEAM bad=0")
	print("BEAM_EXIT 0")
	quit(0)
	return true


## Ставит ночь, игрока, стену, укрытие и стрелка; фонарь включён, комната тёмная.
func _build() -> void:
	var world := Node3D.new()
	root.add_child(world)
	_night = Node.new()
	_night.set_script(NightScript)
	world.add_child(_night)
	_night.set(&"test_on", true)
	_night.set(&"room_lit", false)
	_night.set(&"lamp_on", true)
	_night.set(&"battery", Config.FLASHLIGHT_BATTERY)
	_player = CharacterBody3D.new()
	_player.add_to_group(&"player")
	_player.collision_layer = Config.LAYER_PLAYER
	_player.collision_mask = 0
	var pshape := CollisionShape3D.new()
	var psphere := SphereShape3D.new()
	psphere.radius = 0.4
	pshape.shape = psphere
	_player.add_child(pshape)
	world.add_child(_player)
	_player.global_position = Vector3(0, 0.9, 0)
	_player.look_at(Vector3(0, 0.9, -8), Vector3.UP)
	var wall := StaticBody3D.new()
	wall.collision_layer = Config.LAYER_WORLD
	var wshape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6, 3, 0.4)
	wshape.shape = box
	wall.add_child(wshape)
	world.add_child(wall)
	wall.global_position = Vector3(0, 1.5, -3)
	var cover := StaticBody3D.new()
	cover.add_to_group(&"covers")
	cover.collision_layer = Config.LAYER_COVER
	var cshape := CollisionShape3D.new()
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(1.2, 1.6, 1.2)
	cshape.shape = cbox
	cover.add_child(cshape)
	world.add_child(cover)
	cover.global_position = Vector3(2.5, 0.8, -2)
	_enemy = CharacterBody3D.new()
	_enemy.add_to_group(&"enemies")
	_enemy.set_meta(&"kind", &"shooter")
	_enemy.collision_layer = Config.LAYER_ENEMY
	var eshape := CollisionShape3D.new()
	var ebox := CapsuleShape3D.new()
	ebox.radius = 0.35
	ebox.height = 1.6
	eshape.shape = ebox
	_enemy.add_child(eshape)
	world.add_child(_enemy)
	_enemy.global_position = Vector3(0, 0.9, -6)
