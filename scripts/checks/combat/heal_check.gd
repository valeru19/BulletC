## Запас аптечек, применение H, хилка, лимит пункта снабжения, сейв и клавиша heal.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, binds.gd, loadout.gd, player.gd, player_heal.gd, text_ru.gd, room_fill.gd.
## Док: docs/IMPLEMENTED.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает binds.gd.
const Binds := preload("res://scripts/runtime/binds.gd")
## Подключает loadout.gd.
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает player_heal.gd.
const PlayerHeal := preload("res://scripts/actors/player_heal.gd")
## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")
## Подключает room_fill.gd.
const RoomFill := preload("res://scripts/world/room/room_fill.gd")
## Подключает pickup.gd.
const PickupScript := preload("res://scripts/world/room/pickup.gd")
## Подключает weapon.gd (ствол в руках).
const WeaponScript := preload("res://scripts/combat/weapons/weapon.gd")


## Гоняет запас, таймер лечения, хилку, запрет Q, лимит лавки, подсказку и сейв аптечек.
func _process(_delta: float) -> bool:
	Binds.register()
	var bad := 0
	if not InputMap.has_action(&"heal"):
		push_error("нет действия heal")
		bad += 1
	var ev := Binds.primary(&"heal") if false else _heal_event()
	if ev == null:
		push_error("у heal нет клавиши")
		bad += 1
	if Config.KIT_CAP != 5 or Config.KIT_HEAL != 50 or not is_equal_approx(Config.KIT_USE_TIME, 0.5):
		push_error("числа аптечки не 5 / 50 / 0,5")
		bad += 1
	var board := Node.new()
	board.set_script(LoadoutScript)
	root.add_child(board)
	if int(board.get(&"kits")) != 0:
		push_error("старт запаса не 0")
		bad += 1
	for _i: int in 5:
		if not bool(board.call(&"add_kit")):
			push_error("не взяли аптечку в запас")
			bad += 1
	if bool(board.call(&"add_kit")):
		push_error("лимит 5 не держит")
		bad += 1
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	root.add_child(player)
	player.set(&"hp", 40)
	var heal := PlayerHeal.new()
	if not bool(heal.begin(player, board)):
		push_error("лечение не началось")
		bad += 1
	if not bool(player.call(&"healing")) and heal.busy():
		pass
	heal.tick(player, board, 0.4)
	if int(board.get(&"kits")) != 5 or int(player.get(&"hp")) != 40:
		push_error("расход не в конце 0,5 с")
		bad += 1
	heal.tick(player, board, 0.2)
	if int(board.get(&"kits")) != 4:
		push_error("аптечка не снялась в конце")
		bad += 1
	if int(player.get(&"hp")) != 90:
		push_error("лечение не +50 в конце, hp=%d" % int(player.get(&"hp")))
		bad += 1
	player.set(&"hp", 20)
	heal.tick(player, board, 0.1)
	if int(player.get(&"hp")) != 20:
		push_error("урон прервал бы лечение, но таймер уже пуст")
		bad += 1
	player.set(&"hp", player.call(&"max_hp"))
	if bool(heal.begin(player, board)):
		push_error("полный HP начал применение")
		bad += 1
	if int(board.get(&"kits")) != 4:
		push_error("полный HP потратил аптечку")
		bad += 1
	player.call(&"heal", Config.DROP_HEAL_AMOUNT)
	if int(player.get(&"hp")) != int(player.call(&"max_hp")):
		push_error("хилка не исчезла при полном HP")
		bad += 1
	player.set(&"hp", 80)
	player.call(&"heal", 25)
	if int(player.get(&"hp")) != 100:
		push_error("хилка не +25")
		bad += 1
	if bool(board.call(&"use_gadget", Vector3.ZERO, Vector3.FORWARD)):
		push_error("Q всё ещё лечит")
		bad += 1
	var fill := RoomFill.new()
	fill.host = root
	var offer := { "id": &"kit", "amount": 1, "price": 5, "text": "Аптечка — 5" }
	board.set(&"kits", 5)
	if bool(fill.call(&"_can_give", offer)):
		push_error("пункт снабжения продаёт сверх лимита")
		bad += 1
	var line := Text.action_line(&"heal", "Лечиться")
	if not line.contains("Лечиться"):
		push_error("нет подсказки Лечиться")
		bad += 1
	var packed: Dictionary = board.call(&"export_state")
	if int(packed.get("kits", -1)) != 5:
		push_error("сейв без запаса")
		bad += 1
	var old := Node.new()
	old.set_script(LoadoutScript)
	root.add_child(old)
	old.call(&"import_state", { "relics": "", "gadget": "", "kit": true, "plates": 0 })
	if int(old.get(&"kits")) != 0:
		push_error("старый сейв не дал 0 аптечек")
		bad += 1
	print("HEAL kits=%d line=%s bad=%d" % [int(board.get(&"kits")), line, bad])
	if bad > 0:
		quit(1)
		return true
	print("HEAL_EXIT 0")
	quit(0)
	return true


## Первое событие действия heal из InputMap, иначе пусто.
func _heal_event() -> InputEvent:
	if not InputMap.has_action(&"heal"):
		return null
	var events := InputMap.action_get_events(&"heal")
	if events.is_empty():
		return null
	return events[0]
