## Бронежилет героя: пул, удар сначала по броне, усиленный жилет, ящик, сейв без пластин.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, player.gd, loadout.gd, room_fill.gd, weapon.gd.
## Док: docs/IMPLEMENTED.md › Прокачка.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает loadout.gd.
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")
## Подключает room_fill.gd.
const RoomFill := preload("res://scripts/world/room/room_fill.gd")
## Подключает weapon.gd (ствол в руках).
const WeaponScript := preload("res://scripts/combat/weapons/weapon.gd")


## Гоняет разделение удара, живой урон, подбор, ящик, усиленный жилет и сейв брони.
func _process(_delta: float) -> bool:
	var bad := 0
	bad += _split()
	bad += _hit()
	bad += _pickup()
	bad += _reward()
	bad += _heavy()
	bad += _save()
	print("PLAYER_ARMOR bad=%d" % bad)
	if bad != 0:
		print("PLAYER_ARMOR_EXIT 1")
		quit(1)
		return true
	print("PLAYER_ARMOR_EXIT 0")
	quit(0)
	return true


## split_player_hit: удар сначала снимает броню, остаток идёт в здоровье.
func _split() -> int:
	if Config.PLAYER_ARMOR_MAX != 100:
		return _fail("потолок брони не 100")
	var a: Vector2i = Config.split_player_hit(30, 30)
	if a.x != 0 or a.y != 0:
		return _fail("30 по 30 брони: здоровье %d броня %d" % [a.x, a.y])
	var b: Vector2i = Config.split_player_hit(30, 5)
	if b.x != 25 or b.y != 0:
		return _fail("30 по 5 брони: здоровье %d броня %d" % [b.x, b.y])
	var c: Vector2i = Config.split_player_hit(9, 0)
	if c.x != 9 or c.y != 0:
		return _fail("без брони удар идёт в здоровье")
	return 0


## Живой take_damage сначала снимает armor, остаток — hp.
func _hit() -> int:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	root.add_child(player)
	player.set(&"hp", 100)
	player.set(&"armor", 30)
	player.call(&"take_damage", 30, "арена", false)
	if int(player.get(&"hp")) != 100 or int(player.get(&"armor")) != 0:
		return _fail("удар не снял броню целиком")
	player.set(&"hp", 100)
	player.set(&"armor", 10)
	player.call(&"take_damage", 30, "арена", false)
	if int(player.get(&"hp")) != 80 or int(player.get(&"armor")) != 0:
		return _fail("остаток удара не пошёл в здоровье")
	return 0


## add_armor доводит пул до PLAYER_ARMOR_MAX и не поднимает выше.
func _pickup() -> int:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	root.add_child(player)
	player.set(&"armor", 40)
	if int(player.call(&"add_armor", Config.PLAYER_ARMOR_MAX)) != 60:
		return _fail("полный жилет не довёл до 100")
	if int(player.call(&"add_armor", Config.PLAYER_ARMOR_MAX)) != 0:
		return _fail("второй жилет ушёл сверх 100")
	player.set(&"armor", 55)
	if int(player.call(&"add_armor", Config.PLAYER_ARMOR_MAX, Config.PLAYER_ARMOR_MAX)) != 45:
		return _fail("второй жилет не восполнил до 100")
	if int(player.get(&"armor")) != 100:
		return _fail("пул после второго жилета не 100")
	return 0


## Ящик зачистки: REWARD_AP, REWARD_FIRE, полный жилет; полная обойма ПП.
func _reward() -> int:
	if Config.REWARD_AP != 50 or Config.REWARD_FIRE != 40:
		return _fail("награда зачистки не 50/40")
	var world := Node3D.new()
	root.add_child(world)
	var fill := RoomFill.new()
	fill.setup(world)
	var weapon := Node.new()
	weapon.set_script(WeaponScript)
	world.add_child(weapon)
	weapon.call(&"reset_slots")
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var rows: Array = fill.call(&"_reward_rows", rng, false, false)
	if rows.size() < 4:
		return _fail("в ящике мало рядов")
	var ammo_n := int((rows[0] as Dictionary).get("amount", 0))
	if ammo_n != 50:
		return _fail("бронебойных в ящике %d" % ammo_n)
	var fire_n := int((rows[1] as Dictionary).get("amount", 0))
	if fire_n != 40:
		return _fail("зажигательных в ящике %d" % fire_n)
	var third := StringName((rows[2] as Dictionary).get("id", &""))
	if third != &"armor":
		return _fail("третий ряд не бронежилет")
	if int((rows[2] as Dictionary).get("amount", 0)) != Config.PLAYER_ARMOR_MAX:
		return _fail("жилет ящика не полный")
	var gun := Node.new()
	gun.set_script(WeaponScript)
	world.add_child(gun)
	if String(gun.call(&"full_rounds", &"smg")).length() != 30:
		return _fail("полная обойма ПП не 30")
	if int(gun.call(&"full_stock", &"smg")) < 100:
		return _fail("полный запас ПП мал")
	return 0


## Усиленный жилет даёт PLAYER_ARMOR_HEAVY один раз и принимает удар первым.
func _heavy() -> int:
	if Config.PLAYER_ARMOR_HEAVY != 150:
		return _fail("усиленный пул не 150")
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	root.add_child(player)
	if int(player.call(&"max_armor")) != 100:
		return _fail("базовый потолок не 100")
	if not bool(player.call(&"wear_heavy_armor")):
		return _fail("усиленный жилет не наделся")
	if int(player.call(&"max_armor")) != 150 or int(player.get(&"armor")) != 150:
		return _fail("усиленный жилет не дал 150")
	if bool(player.call(&"wear_heavy_armor")):
		return _fail("усиленный жилет надели второй раз")
	player.set(&"armor", 40)
	player.call(&"take_damage", 30, "арена", false)
	if int(player.get(&"armor")) != 10 or int(player.get(&"hp")) != 100:
		return _fail("усиленный пул не принял удар первым")
	return 0


## Сейв пишет armor и armor_heavy; старые plates не становятся бронёй.
func _save() -> int:
	for node in root.get_children():
		if node.is_in_group(&"player") or node.is_in_group(&"loadout"):
			node.free()
	var board := Node.new()
	board.set_script(LoadoutScript)
	root.add_child(board)
	var hero := CharacterBody3D.new()
	hero.set_script(PlayerScript)
	root.add_child(hero)
	board.call(&"import_state", { "relics": "", "gadget": "", "kit": true, "plates": 2 })
	if int(hero.get(&"armor")) != 0:
		return _fail("старые пластины сейва снова стали бронёй")
	board.call(&"import_state", { "relics": "", "gadget": "", "kit": true, "armor": 70 })
	if int(hero.get(&"armor")) != 70:
		return _fail("пул брони не прочитался из сейва")
	board.call(&"import_state", { "relics": "", "gadget": "", "kit": true })
	if int(hero.get(&"armor")) != 0:
		return _fail("старый сейв без брони не дал 0")
	board.call(
		&"import_state",
		{ "relics": "", "gadget": "", "kit": true, "armor": 140, "armor_heavy": true },
	)
	if int(hero.get(&"armor")) != 140 or not bool(hero.get(&"armor_heavy")):
		return _fail("сейв не вернул усиленный пул")
	var packed: Dictionary = board.call(&"export_state")
	if packed.has("plates"):
		return _fail("сейв снова пишет пластины")
	if int(packed.get("armor", -1)) != 140:
		return _fail("сейв не пишет пул брони")
	if packed.get("armor_heavy", false) != true:
		return _fail("сейв не пишет усиленный жилет")
	return 0


## Печатает ошибку и возвращает 1.
func _fail(why: String) -> int:
	push_error(why)
	return 1
