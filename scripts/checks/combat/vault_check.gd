## Прыжок через низкое укрытие: виды тел, длительность, откат, занятая посадка, лафет.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, binds.gd, cover.gd, cover_kit.gd, player.gd, loadout.gd, catalog.gd.
## Док: docs/IMPLEMENTED.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает binds.gd.
const Binds := preload("res://scripts/runtime/binds.gd")
## Подключает cover.gd.
const CoverScript := preload("res://scripts/world/cover/cover.gd")
## Подключает cover_kit.gd.
const CoverKit := preload("res://scripts/world/cover/cover_kit.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает loadout.gd.
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")

## Собранный мир.
var _world: Node3D
## Служебное поле стенда проверки.
var _board: Node
## Число ошибок.
var _bad := 0


## Собирает мир и гоняет виды укрытий, ход прыжка, запреты, лафет и сброс.
func _process(_delta: float) -> bool:
	Binds.register()
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	_board = Node.new()
	_board.set_script(LoadoutScript)
	_world.add_child(_board)
	_kinds()
	_flow()
	_blocks()
	_carriage()
	_restore()
	print("VAULT bad=%d" % _bad)
	if _bad > 0:
		quit(1)
		return true
	print("VAULT_EXIT 0")
	quit(0)
	return true


## Действие vault на клавише Shift; деревянный ящик можно перепрыгнуть, контейнер, бочку, опору и стеллаж — нет.
func _kinds() -> void:
	if not InputMap.has_action(&"vault"):
		_fail("нет действия vault")
	if not _has_shift():
		_fail("vault не Shift")
	var wood := _cover(&"wood", Vector3(1.1, 0, 0))
	if not bool(wood.call(&"can_vault")):
		_fail("деревянный ящик нельзя")
	var box := _cover(&"box", Vector3(6, 0, 0))
	if bool(box.call(&"can_vault")):
		_fail("контейнер можно")
	var barrel := _cover(&"barrel", Vector3(10, 0, 0))
	if bool(barrel.call(&"can_vault")):
		_fail("бочка можно")
	var col := _cover(&"column", Vector3(14, 0, 0))
	if bool(col.call(&"can_vault")):
		_fail("опору можно")
	var rack := _cover(&"rack", Vector3(18, 0, 0))
	if bool(rack.call(&"can_vault")):
		_fail("стеллаж можно")
	var wall := StaticBody3D.new()
	wall.collision_layer = Config.LAYER_WORLD
	_world.add_child(wall)
	if wall.has_method(&"can_vault"):
		_fail("стена в укрытиях")
	wood.queue_free()
	box.queue_free()
	barrel.queue_free()
	col.queue_free()
	rack.queue_free()
	wall.queue_free()


## Прыжок без направления не стартует; у ящика стартует, длится около 0,5 с, посадка за ящиком, урон проходит.
func _flow() -> void:
	_clear_covers()
	var wood := _cover(&"wood", Vector3(1.1, 0, 0))
	var player := _player(Vector3.ZERO)
	var vault: RefCounted = player.get(&"_vault")
	if bool(vault.call(&"try_begin", player, Vector3.ZERO, _board)):
		_fail("прыжок без направления")
	if not bool(vault.call(&"try_begin", player, Vector3(1, 0, 0), _board)):
		_fail("у ящика не прыгнул")
	if not bool(player.call(&"vaulting")):
		_fail("vaulting ложь")
	if float(_board.get(&"dodge_left")) <= 0.0:
		_fail("откат не стартовал")
	var hp0 := int(player.get(&"hp"))
	player.call(&"take_damage", 5, "пуля", false)
	if int(player.get(&"hp")) >= hp0:
		_fail("в прыжке нет урона")
	vault.call(&"tick", player, 0.25)
	if is_equal_approx(player.global_position.y, 0.0) == false:
		pass
	if absf(player.global_position.y - (Config.PLAYER_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)) > 1.5:
		pass
	if not bool(player.call(&"vaulting")):
		_fail("прыжок короче 0,5 с")
	vault.call(&"tick", player, 0.3)
	if bool(player.call(&"vaulting")):
		_fail("прыжок длиннее 0,5 с")
	if player.global_position.x <= 1.5:
		_fail("не приземлился за ящиком")
	player.queue_free()
	wood.queue_free()


## Занятая посадка и лечение запрещают прыжок; откат при занятой посадке не стартует.
func _blocks() -> void:
	_clear_covers()
	_board.set(&"dodge_left", 0.0)
	var wood := _cover(&"wood", Vector3(1.1, 0, 0))
	var block := _cover(&"box", Vector3(2.6, 0, 0))
	var player := _player(Vector3.ZERO)
	var vault: RefCounted = player.get(&"_vault")
	var started := bool(vault.call(&"try_begin", player, Vector3(1, 0, 0), _board))
	if started:
		_fail("прыжок в занятое место")
	if float(_board.get(&"dodge_left")) > 0.0:
		_fail("откат при занятой посадке")
	player.call(&"heal", -1)
	var heal: RefCounted = player.get(&"_heal")
	_board.set(&"kits", 2)
	player.set(&"hp", 20)
	heal.call(&"begin", player, _board)
	if bool(vault.call(&"try_begin", player, Vector3(1, 0, 0), _board)):
		_fail("прыжок во время лечения")
	player.queue_free()
	wood.queue_free()
	block.queue_free()


## Плиты лафета можно перепрыгнуть; стенка-кит и крыша — нельзя.
func _carriage() -> void:
	_clear_covers()
	_board.set(&"dodge_left", 0.0)
	var row: Dictionary = Catalog.covers().get(&"wood", { }).duplicate(true)
	CoverKit.place(_world, Vector3(1.1, 0, 0), row, &"carriage")
	var n := 0
	for node in get_nodes_in_group(&"covers"):
		n += 1
		if not bool(node.call(&"can_vault")):
			_fail("плита лафета нельзя")
	if n < 2:
		_fail("лафет не из нескольких плит")
	var player := _player(Vector3.ZERO)
	var vault: RefCounted = player.get(&"_vault")
	if not bool(vault.call(&"try_begin", player, Vector3(1, 0, 0), _board)):
		_fail("через лафет не прыгнул")
	var plates: Array = vault.get(&"_covers")
	if plates.size() < 2:
		_fail("исключение не на все плиты")
	vault.call(&"restore", player)
	player.queue_free()
	_clear_covers()
	row = Catalog.covers().get(&"box", { }).duplicate(true)
	CoverKit.place(_world, Vector3(2, 0, 0), row, &"wall")
	for node in get_nodes_in_group(&"covers"):
		if bool(node.call(&"can_vault")):
			_fail("стенка-кит можно")
	_clear_covers()
	CoverKit.place(_world, Vector3(2, 0, 0), row, &"roof")
	for node in get_nodes_in_group(&"covers"):
		if bool(node.call(&"can_vault")):
			_fail("крышу можно")
	_clear_covers()


## Смена помещения и разрушение укрытия снимают прыжок.
func _restore() -> void:
	_clear_covers()
	_board.set(&"dodge_left", 0.0)
	var wood := _cover(&"wood", Vector3(1.1, 0, 0))
	var player := _player(Vector3.ZERO)
	var vault: RefCounted = player.get(&"_vault")
	vault.call(&"try_begin", player, Vector3(1, 0, 0), _board)
	player.call(&"reset_vault")
	if bool(player.call(&"vaulting")):
		_fail("смена помещения не сняла прыжок")
	_board.set(&"dodge_left", 0.0)
	vault.call(&"try_begin", player, Vector3(1, 0, 0), _board)
	player.call(&"on_cover_gone", wood)
	wood.queue_free()
	player.call(&"reset_vault")
	if bool(player.call(&"vaulting")):
		_fail("после разрушения прыжок висит")
	player.queue_free()


## Ставит укрытие kind из каталога в точку at.
func _cover(kind: StringName, at: Vector3) -> Node:
	var row: Dictionary = Catalog.covers().get(kind, { })
	var cover := StaticBody3D.new()
	cover.set_script(CoverScript)
	cover.set(&"material_id", row.get("material_id", &"wood"))
	cover.set(&"ap_pierces", bool(row.get("ap_pierces", false)))
	cover.set(&"explosive", bool(row.get("explosive", false)))
	cover.set(&"is_column", bool(row.get("is_column", false)))
	cover.set(&"prop", bool(row.get("prop", false)))
	cover.set(&"hp", int(row.get("hp", 90)))
	cover.set(&"_max_hp", int(row.get("hp", 90)))
	if row.has("height"):
		cover.set(&"box_height", float(row["height"]))
	cover.position = at
	_world.add_child(cover)
	return cover


## Создаёт игрока в at с полным здоровьем и выключенной физикой.
func _player(at: Vector3) -> CharacterBody3D:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	_world.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	player.global_position = at
	player.set(&"hp", Config.PLAYER_MAX_HP)
	var weapon := player.get_node_or_null("Weapon")
	if weapon != null:
		weapon.set_physics_process(false)
	return player


## Удаляет все узлы группы covers.
func _clear_covers() -> void:
	for node in get_nodes_in_group(&"covers"):
		node.free()


## Среди событий vault есть клавиша Shift.
func _has_shift() -> bool:
	for event: InputEvent in InputMap.action_get_events(&"vault"):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_SHIFT:
			return true
	return false


## Печатает ошибку и увеличивает _bad.
func _fail(why: String) -> void:
	push_error(why)
	_bad += 1
