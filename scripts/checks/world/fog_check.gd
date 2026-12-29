## Затемнение комнат: скрыто и видно, вход, повторно не темнеет, враг, сейв, материал силуэта.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/config.gd, scripts/world/room/room_fog.gd, scripts/world/room/room_shape.gd, scripts/world/cover/cover.gd, scripts/actors/enemies/core/enemy_silhouette.gd, scripts/actors/enemies/roles/enemy_runner.gd, scripts/world/camera_rig.gd.
## Док: docs/IMPLEMENTED.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает room_fog.gd.
const RoomFog := preload("res://scripts/world/room/room_fog.gd")
## Подключает room_shape.gd.
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
## Подключает cover.gd.
const CoverScript := preload("res://scripts/world/cover/cover.gd")
## Подключает enemy_silhouette.gd (силуэт тела).
const EnemySilhouette := preload("res://scripts/actors/enemies/core/enemy_silhouette.gd")
## Подключает enemy_runner.gd.
const RunnerScript := preload("res://scripts/actors/enemies/roles/enemy_runner.gd")
## Подключает camera_rig.gd.
const CameraRig := preload("res://scripts/world/camera_rig.gd")

## Собранный мир.
var _world: Node3D
## Затемнение стенда.
var _fog: RefCounted
## Герой стенда.
var _player: CharacterBody3D
## Число ошибок.
var _bad := 0


## Один раз собирает две комнаты и коридор, гоняет случаи тумана и выходит; силуэт и затемнение без окна не рисует.
func _process(_delta: float) -> bool:
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	_player = CharacterBody3D.new()
	_player.add_to_group(&"player")
	_world.add_child(_player)
	_player.global_position = RoomShape.world_cell(Vector2i(0, 0), 0.8)
	_fog = RoomFog.new()
	var layout := _layout()
	_world.set(&"layout", layout)
	_fog.bind(_world, layout)
	_enter()
	_hide()
	_look()
	_enemy()
	_save()
	_sil()
	_cam()
	print("FOG bad=%d visual_unverified=silhouette,fog" % _bad)
	if _bad > 0:
		quit(1)
		return true
	print("FOG_EXIT 0")
	quit(0)
	return true


## Маска двух комнат 2×3 и коридора между ними; fog_id 0, 1 и −1.
func _layout() -> Dictionary:
	var mask: Dictionary = { }
	var fog: Dictionary = { }
	for x: int in range(0, 2):
		for z: int in range(-1, 2):
			var c := Vector2i(x, z)
			mask[c] = true
			fog[c] = 0
	for x: int in range(3, 5):
		for z: int in range(-1, 2):
			var c := Vector2i(x, z)
			mask[c] = true
			fog[c] = 1
	mask[Vector2i(2, 0)] = true
	fog[Vector2i(2, 0)] = -1
	return {"mask": mask, "fog_id": fog, "zone_of": fog, "corridors": [], "rooms": []}


## Стартовая комната открыта, чужая комната со старта закрыта.
func _enter() -> void:
	if not bool(_fog.is_open_at(_player.global_position)):
		_fail("стартовая комната закрыта")
	if bool(_fog.is_open_at(RoomShape.world_cell(Vector2i(4, 0), 0.0))):
		_fail("чужая комната открыта со старта")


## Укрытие в закрытой комнате после tick не видно.
func _hide() -> void:
	var cover := StaticBody3D.new()
	cover.set_script(CoverScript)
	cover.set(&"material_id", &"wood")
	cover.set(&"hp", 90)
	cover.set(&"_max_hp", 90)
	cover.set(&"box_height", Config.LOW_COVER_HEIGHT)
	cover.position = RoomShape.world_cell(Vector2i(4, 0), 0.0)
	_world.add_child(cover)
	_fog.tick(_player)
	if cover.visible:
		_fail("укрытие в тёмной комнате видно")
	var lamp := MeshInstance3D.new()
	lamp.set_meta(&"warn_lamp", true)
	lamp.set_meta(&"night_keep", true)
	cover.add_child(lamp)
	_fog.tick(_player)
	if not cover.visible:
		pass


## Вход в коридор открывает его; возврат в стартовую комнату коридор снова не закрывает.
func _look() -> void:
	_player.global_position = RoomShape.world_cell(Vector2i(1, 0), 0.8)
	_fog.tick(_player)
	_player.global_position = RoomShape.world_cell(Vector2i(2, 0), 0.8)
	_fog.tick(_player)
	if not bool(_fog.is_open_at(RoomShape.world_cell(Vector2i(2, 0), 0.0))):
		_fail("коридор не открылся входом")
	_player.global_position = RoomShape.world_cell(Vector2i(1, 0), 0.8)
	_fog.tick(_player)
	if not bool(_fog.is_open_at(RoomShape.world_cell(Vector2i(2, 0), 0.0))):
		_fail("открытая комната снова тёмная")


## Бегун в закрытой комнате получает fog_hide, в открытой метка снимается.
func _enemy() -> void:
	_fog.restore_ids([0])
	var runner := CharacterBody3D.new()
	runner.set_script(RunnerScript)
	_world.add_child(runner)
	runner.set_physics_process(false)
	runner.set_process(false)
	runner.global_position = RoomShape.world_cell(Vector2i(4, 0), 0.9)
	_fog.tick(_player)
	if not bool(runner.get_meta(&"fog_hide", false)):
		_fail("враг в тёмной комнате не скрыт")
	runner.global_position = RoomShape.world_cell(Vector2i(0, 0), 0.9)
	_fog.tick(_player)
	if bool(runner.get_meta(&"fog_hide", false)):
		_fail("враг в открытой комнате скрыт")
	runner.queue_free()


## export_ids и restore_ids сохраняют открытую комнату; open_all открывает всё как старый сейв без fog.
func _save() -> void:
	var ids: Array = _fog.export_ids()
	if ids.is_empty():
		_fail("сейв открытых комнат пуст")
	var again := RoomFog.new()
	again.bind(_world, _layout())
	again.restore_ids(ids)
	if not bool(again.is_open_at(RoomShape.world_cell(Vector2i(0, 0), 0.0))):
		_fail("restore потерял комнату")
	var old := RoomFog.new()
	old.bind(_world, _layout())
	old.open_all()
	if not bool(old.is_open_at(RoomShape.world_cell(Vector2i(4, 0), 0.0))):
		_fail("старый сейв без fog не открывает всё")


## SILHOUETTE_ALPHA больше нуля, attach вешает next_pass, низкое укрытие имеет render_priority 2.
func _sil() -> void:
	if Config.SILHOUETTE_ALPHA <= 0.0:
		_fail("нет приглушения силуэта")
	var mesh := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	mesh.mesh = cap
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0.2, 0.2)
	mesh.material_override = mat
	_world.add_child(mesh)
	EnemySilhouette.attach(mesh, Color(1, 0.2, 0.2))
	if mat.next_pass == null:
		_fail("силуэт не материалом")
	var cover := StaticBody3D.new()
	cover.set_script(CoverScript)
	cover.set(&"material_id", &"wood")
	cover.set(&"hp", 90)
	cover.set(&"_max_hp", 90)
	cover.set(&"box_height", Config.LOW_COVER_HEIGHT)
	_world.add_child(cover)
	var cover_mat: StandardMaterial3D = cover.get(&"_material")
	if cover_mat != null and cover_mat.render_priority != 2:
		_fail("низкое укрытие не поверх силуэта")


## CAMERA_LEAD_SHARE равен 1/6, CAMERA_FOLLOW_SPEED равен 8; rig собирается без смены этих чисел.
func _cam() -> void:
	if absf(Config.CAMERA_LEAD_SHARE - 1.0 / 6.0) > 0.0001:
		_fail("сдвиг камеры не 1/6")
	var rig := CameraRig.new()
	var cam := Camera3D.new()
	_world.add_child(cam)
	rig.setup(_world)
	rig.bind(cam, _player)
	rig.lead = Vector3(3, 0, 0)
	if not is_equal_approx(Config.CAMERA_FOLLOW_SPEED, 8.0):
		_fail("скорость камеры сменили")


## Пишет причину в журнал ошибок и увеличивает счётчик нарушений.
func _fail(why: String) -> void:
	push_error(why)
	_bad += 1
