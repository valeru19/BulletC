## Пункт снабжения на каждом объекте, цены, усиленный жилет, лимит аптечек.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, layout.gd, room_fill.gd, weapon.gd, loadout.gd, player.gd, flow.gd.
## Док: docs/BALANCE.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает room_fill.gd.
const RoomFill := preload("res://scripts/world/room/room_fill.gd")
## Подключает weapon.gd (ствол в руках).
const WeaponScript := preload("res://scripts/combat/weapons/weapon.gd")
## Подключает loadout.gd.
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает flow.gd.
const FlowScript := preload("res://scripts/runtime/flow.gd")


## Сверяет наличие лавки на 80 картах, цены и запрет покупки сверх лимита.
func _process(_delta: float) -> bool:
	var bad := 0
	bad += _shop_on_floor()
	bad += _prices()
	bad += _limits()
	print("SHOP bad=%d" % bad)
	if bad != 0:
		print("SHOP_EXIT 1")
		quit(1)
		return true
	print("SHOP_EXIT 0")
	quit(0)
	return true


## На каждом объекте есть пункт снабжения.
func _shop_on_floor() -> int:
	for seed_i: int in 80:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + seed_i * 17
		var map: Dictionary = Layout.make_map(rng)
		for floor_row: Dictionary in map["floors"]:
			var found := false
			for node: Dictionary in floor_row["nodes"]:
				if StringName(node.get("type", &"")) == Layout.ROOM_SHOP:
					found = true
					break
			if not found:
				return _bad("на объекте нет пункта снабжения, код %d" % rng.seed)
	return 0


## Цены как в задаче H, повышенная сложность вверх.
func _prices() -> int:
	if Config.MERCHANT_PACK_AMMO != 8 or Config.MERCHANT_AMMO_COST != 1:
		return _bad("обычные патроны не 8 за 1")
	if Config.MERCHANT_PACK_SPECIAL != 4 or Config.MERCHANT_SPECIAL_COST != 1:
		return _bad("спецпатроны не 4 за 1")
	if Config.MERCHANT_HEAL_COST != 5:
		return _bad("аптечка не 5")
	if Config.MERCHANT_ARMOR_COST != 6:
		return _bad("жилет не 6")
	if Config.MERCHANT_ARMOR_HEAVY_COST != 20:
		return _bad("усиленный жилет не 20")
	if Config.MERCHANT_STIM_COST != 8:
		return _bad("первитин не 8")
	var flow := Node.new()
	flow.set_script(FlowScript)
	root.add_child(flow)
	flow.set(&"difficulty", &"hard")
	if int(flow.call(&"priced", 1)) != 2:
		flow.free()
		return _bad("1 × 1,4 не округлилось вверх до 2")
	if int(flow.call(&"priced", 5)) != 7:
		flow.free()
		return _bad("5 × 1,4 не 7")
	if int(flow.call(&"priced", 6)) != 9:
		flow.free()
		return _bad("6 × 1,4 не округлилось вверх до 9")
	if int(flow.call(&"priced", 20)) != 28:
		flow.free()
		return _bad("20 × 1,4 не 28")
	flow.free()
	var world := Node3D.new()
	root.add_child(world)
	var fill := RoomFill.new()
	fill.setup(world)
	var weapon := Node.new()
	weapon.set_script(WeaponScript)
	world.add_child(weapon)
	weapon.call(&"reset_slots")
	var rows: Array = fill.call(&"_merchant_rows", RandomNumberGenerator.new())
	world.free()
	var ids: Dictionary = { }
	for row: Dictionary in rows:
		ids[StringName(row.get("id", &""))] = true
		if StringName(row.get("id", &"")) == &"stim" and int(row.get("price", 0)) != 8:
			return _bad("первитин в рядах не за 8")
	if not ids.has(&"armor_heavy"):
		return _bad("усиленного жилета нет в пункте снабжения")
	if ids.has(&"shotgun"):
		return _bad("пункт снабжения снова продаёт дробовик")
	if not ids.has(&"attachment"):
		return _bad("пункт снабжения не продаёт обвесы")
	return 0


## Полный запас аптечек и повторный усиленный жилет закрывают покупку.
func _limits() -> int:
	var world := Node3D.new()
	root.add_child(world)
	var fill := RoomFill.new()
	fill.setup(world)
	var board := Node.new()
	board.set_script(LoadoutScript)
	world.add_child(board)
	board.set(&"kits", Config.KIT_CAP)
	if bool(fill.call(&"_can_give", { "id": &"kit", "amount": 1, "price": 5 })):
		world.free()
		return _bad("аптечка продаётся при полном запасе")
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	world.add_child(player)
	player.call(&"wear_heavy_armor")
	if bool(fill.call(&"_can_give", { "id": &"armor_heavy", "price": 20 })):
		world.free()
		return _bad("усиленный жилет продаётся повторно")
	world.free()
	return 0


## Печатает ошибку и возвращает 1.
func _bad(why: String) -> int:
	push_error(why)
	return 1
