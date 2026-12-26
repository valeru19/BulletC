## Броня героя: доля удара как в Doom Eternal, потолок, награда ящика, сейв пластин.
## Проверка, в игру не входит. Док: docs/IMPLEMENTED.md › Прокачка
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const PlayerScript := preload("res://scripts/actors/player.gd")
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")
const RoomFill := preload("res://scripts/world/room/room_fill.gd")
const WeaponScript := preload("res://scripts/combat/weapons/weapon.gd")


func _process(_delta: float) -> bool:
	var bad := 0
	bad += _split()
	bad += _hit()
	bad += _pickup()
	bad += _reward()
	bad += _save()
	print("PLAYER_ARMOR bad=%d" % bad)
	if bad != 0:
		print("PLAYER_ARMOR_EXIT 1")
		quit(1)
		return true
	print("PLAYER_ARMOR_EXIT 0")
	quit(0)
	return true


func _split() -> int:
	var a: Vector2i = Config.split_player_hit(30, 30)
	if a.x != 10 or a.y != 10:
		return _fail("30 по 30 брони: здоровье %d броня %d" % [a.x, a.y])
	var b: Vector2i = Config.split_player_hit(30, 5)
	if b.x != 25 or b.y != 0:
		return _fail("30 по 5 брони: здоровье %d броня %d" % [b.x, b.y])
	var c: Vector2i = Config.split_player_hit(9, 0)
	if c.x != 9 or c.y != 0:
		return _fail("без брони удар идёт в здоровье")
	return 0


func _hit() -> int:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	root.add_child(player)
	player.set(&"hp", 100)
	player.set(&"armor", 30)
	player.call(&"take_damage", 30, "арена", false)
	if int(player.get(&"hp")) != 90 or int(player.get(&"armor")) != 10:
		return _fail("удар не поделил броню и здоровье")
	return 0


func _pickup() -> int:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	root.add_child(player)
	player.set(&"armor", 40)
	if int(player.call(&"add_armor", Config.ARMOR_VEST)) != 10:
		return _fail("жилет не упёрся в 50")
	if int(player.call(&"add_armor", Config.ARMOR_SHARD)) != 0:
		return _fail("осколок пролез сверх 50")
	if int(player.call(&"add_armor", 20, Config.PLAYER_ARMOR_OVER)) != 20:
		return _fail("богатый жилет не дал сверх 50")
	return 0


func _reward() -> int:
	if Config.REWARD_AP < 150 or Config.REWARD_FIRE < 100:
		return _fail("награда зачистки снова крохи")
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
		return _fail("в ящике меньше четырёх рядов")
	var ammo_n := int((rows[0] as Dictionary).get("amount", 0))
	if ammo_n < 150:
		return _fail("бронебойных в ящике %d" % ammo_n)
	var fire_n := int((rows[1] as Dictionary).get("amount", 0))
	if fire_n < 100:
		return _fail("зажигательных в ящике %d" % fire_n)
	var third := StringName((rows[2] as Dictionary).get("id", &""))
	if third != &"armor" and third != &"heal":
		return _fail("третий ряд не броня")
	var gun := Node.new()
	gun.set_script(WeaponScript)
	world.add_child(gun)
	if String(gun.call(&"full_rounds", &"smg")).length() != 30:
		return _fail("полная обойма ПП не 30")
	if int(gun.call(&"full_stock", &"smg")) < 100:
		return _fail("полный запас ПП мал")
	return 0


func _save() -> int:
	var board := Node.new()
	board.set_script(LoadoutScript)
	root.add_child(board)
	board.call(&"import_state", { "relics": "", "gadget": "", "kit": true, "plates": 2 })
	var hero := root.get_tree().get_first_node_in_group(&"player")
	if hero == null or int(hero.get(&"armor")) != 50:
		return _fail("две пластины сейва не стали жилетом")
	return 0


func _fail(why: String) -> int:
	push_error(why)
	return 1
