## Доход Средств: подбор патронов платит при любом стволе; осада с подбора не дублирует кассу.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, weapon.gd, pickup.gd, ctx_stub.gd.
## Док: docs/BALANCE.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает weapon.gd (ствол в руках).
const WeaponScript := preload("res://scripts/combat/weapons/weapon.gd")
## Подключает pickup.gd.
const PickupScript := preload("res://scripts/world/room/pickup.gd")
## Подключает ctx_stub.gd.
const CtxStub := preload("res://scripts/checks/runtime/ctx_stub.gd")


## Сверяет вилки Средств, масштаб объектов, подбор при любом стволе и кассу осады.
func _process(_delta: float) -> bool:
	var bad := 0
	bad += _spans()
	bad += _floor_scale()
	bad += _pickup_any_gun()
	bad += _siege_keeps_death_pay()
	print("INCOME bad=%d" % bad)
	if bad != 0:
		print("INCOME_EXIT 1")
		quit(1)
		return true
	print("INCOME_EXIT 0")
	quit(0)
	return true


## Базовые вилки Средств совпадают с задачей H.
func _spans() -> int:
	if Config.SCRAP_START != 0:
		return _bad("старт Средств не 0")
	if Config.scrap_span(&"runner") != Vector2i(2, 2):
		return _bad("обычный труп не 2 Средства")
	if Config.scrap_span(&"elite") != Vector2i(8, 12):
		return _bad("элита не 8–12")
	if Config.scrap_span(&"officer") != Vector2i(8, 12):
		return _bad("офицер не 8–12")
	if Config.scrap_span(&"mini_0") != Vector2i(15, 25):
		return _bad("командир группы не 15–25")
	if Config.scrap_span(&"boss_0") != Vector2i(25, 40):
		return _bad("командир объекта не 25–40")
	if Config.SIEGE_SCRAP_MIN != 2 or Config.SIEGE_SCRAP_MAX != 4:
		return _bad("осада рядовой не 2–4")
	if Config.SIEGE_ELITE_SCRAP_MIN != 8 or Config.SIEGE_ELITE_SCRAP_MAX != 12:
		return _bad("осада элита не 8–12")
	if Config.ammo_span(&"runner") != Vector2i(9, 14):
		return _bad("налётчик склада не 9–14 патронов")
	if absf(Config.RESOURCE_DROP_MULT - 1.0) > 0.0001:
		return _bad("множитель дропа не 1,0")
	return 0


## Склад / цех / двор масштабируют обычные 2 Средства.
func _floor_scale() -> int:
	if Config.scale_loot(2, 0) != 2:
		return _bad("склад не ×1,0")
	if Config.scale_loot(2, 1) != 3:
		return _bad("цех не ×1,5")
	if Config.scale_loot(2, 2) != 4:
		return _bad("двор не ×2,2")
	if Config.roll_scrap(&"runner", 0) != 2:
		return _bad("налётчик склада не 2")
	if Config.roll_scrap(&"runner", 1) != 3:
		return _bad("налётчик цеха не 3")
	if Config.roll_scrap(&"runner", 2) != 4:
		return _bad("налётчик двора не 4")
	return 0


## Подбор коробки с gun_id кладёт патроны и Средства.
func _pickup_any_gun() -> int:
	for gun: StringName in [&"rifle", &"smg", &"revolver", &"shotgun"]:
		var world := Node3D.new()
		root.add_child(world)
		current_scene = world
		var player := CharacterBody3D.new()
		player.add_to_group(&"player")
		world.add_child(player)
		player.global_position = Vector3.ZERO
		var weapon := Node.new()
		weapon.set_script(WeaponScript)
		world.add_child(weapon)
		weapon.set_physics_process(false)
		weapon.call(&"reset_slots")
		if gun != &"revolver":
			weapon.call(&"apply_start", gun)
		var before := int(weapon.get(&"scrap"))
		var box := Node3D.new()
		box.set_script(PickupScript)
		box.set("kind", &"shell" if gun == &"shotgun" else &"ammo")
		box.set("amount", 8)
		box.set("gun_id", gun)
		box.set("scrap_pay", 2)
		world.add_child(box)
		box.global_position = Vector3(0.2, 0.4, 0.0)
		box.call(&"_physics_process", 0.016)
		var after := int(weapon.get(&"scrap"))
		world.free()
		if after != before + 2:
			return _bad("подбор с gun_id %s дал Средств %d вместо %d" % [gun, after, before + 2])
	return 0


## В осаде подбор патронов Средства не дублирует: касса на смерти тела.
func _siege_keeps_death_pay() -> int:
	var world := Node3D.new()
	root.add_child(world)
	var siege := Node.new()
	siege.set_script(DummySiege)
	siege.add_to_group(&"siege")
	world.add_child(siege)
	var player := CharacterBody3D.new()
	player.add_to_group(&"player")
	world.add_child(player)
	var weapon := Node.new()
	weapon.set_script(WeaponScript)
	world.add_child(weapon)
	weapon.set_physics_process(false)
	weapon.call(&"reset_slots")
	var box := Node3D.new()
	box.set_script(PickupScript)
	box.set("kind", &"ammo")
	box.set("amount", 8)
	box.set("gun_id", &"rifle")
	box.set("scrap_pay", 2)
	world.add_child(box)
	box.global_position = Vector3(0.2, 0.4, 0.0)
	player.global_position = Vector3.ZERO
	box.call(&"_physics_process", 0.016)
	var scrap := int(weapon.get(&"scrap"))
	world.free()
	if scrap != 0:
		return _bad("осада начислила Средства с подбора")
	return 0


## Печатает ошибку и возвращает 1.
func _bad(why: String) -> int:
	push_error(why)
	return 1


## Заглушка осады: active всегда истина, чтобы подбор не платил Средства.
class DummySiege extends Node:
	## Осада считается включённой.
	func active() -> bool:
		return true
