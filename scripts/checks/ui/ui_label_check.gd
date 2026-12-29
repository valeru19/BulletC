## В игровой зоне нет надписей: ни над противниками, ни на предметах.
## Проверка, в игру не входит. Ставит pickup.gd, door.gd, enemy_shooter.gd, boss.gd.
## Док: docs/IMPLEMENTED.md › Оружие; docs/CODE_GUIDE.md
extends SceneTree

## Подключает pickup.gd.
const PickupScript := preload("res://scripts/world/room/pickup.gd")
## Подключает door.gd.
const DoorScript := preload("res://scripts/world/room/door.gd")
## Подключает pedestal.gd.
const PedestalScript := preload("res://scripts/world/room/pedestal.gd")
## Подключает merchant.gd.
const MerchantScript := preload("res://scripts/world/room/merchant.gd")
## Подключает hazard.gd.
const HazardScript := preload("res://scripts/world/hazards/hazard.gd")
## Подключает fixture.gd.
const FixtureScript := preload("res://scripts/world/hazards/fixture.gd")
## Подключает enemy_shooter.gd.
const ShooterScript := preload("res://scripts/actors/enemies/roles/enemy_shooter.gd")
## Подключает boss.gd.
const BossScript := preload("res://scripts/actors/boss.gd")

## Прогон уже запущен.
var _ran := false


## Один раз проверяет, что в мире нет надписей над телами и предметами.
func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var bad := _run()
	print("LABEL bad=%d" % bad)
	if bad > 0:
		push_error("в игровой зоне остались надписи")
		quit(1)
		return true
	print("LABEL_EXIT 0")
	quit(0)
	return true


## Ставит предметы, дверь и тела и ищет Label3D.
func _run() -> int:
	var world := Node3D.new()
	root.add_child(world)
	var bad := 0
	bad += _quiet(world, _pickup())
	bad += _quiet(world, _door())
	bad += _quiet(world, _node(PedestalScript))
	bad += _quiet(world, _node(MerchantScript))
	var gas := StaticBody3D.new()
	gas.set_script(HazardScript)
	gas.set(&"kind", &"gas")
	bad += _quiet(world, gas)
	var gate := StaticBody3D.new()
	gate.set_script(FixtureScript)
	gate.set(&"mode", &"gate")
	bad += _quiet(world, gate)
	var shooter := CharacterBody3D.new()
	shooter.set_script(ShooterScript)
	bad += _quiet(world, shooter)
	shooter.call(&"_begin_reload")
	if _has_label(shooter):
		bad += 1
		print("надпись на перезарядке стрелка")
	var boss := CharacterBody3D.new()
	boss.set_script(BossScript)
	bad += _quiet(world, boss)
	return bad


## Создаёт подбор патронов.
func _pickup() -> Node3D:
	var body := Node3D.new()
	body.set_script(PickupScript)
	body.set(&"kind", &"ammo")
	body.set(&"amount", 8)
	return body


## Создаёт дверь с заголовком.
func _door() -> Node3D:
	var body := Node3D.new()
	body.set_script(DoorScript)
	body.set(&"title", "Дверь")
	return body


## Создаёт узел с заданным скриптом.
func _node(script: Script) -> Node3D:
	var body := Node3D.new()
	body.set_script(script)
	return body


## Считает надписи Label3D на узле. Ноль — чисто.
func _quiet(world: Node, body: Node) -> int:
	if body.get_script() == null:
		print("скрипт не встал на %s" % body.name)
		return 1
	world.add_child(body)
	if _has_label(body):
		print("надпись на %s" % body.get_script().resource_path)
		return 1
	return 0


## У узла есть дочерний Label3D.
func _has_label(body: Node) -> bool:
	for child in body.get_children():
		if child is Label3D:
			return true
		if child is Node and _has_label(child):
			return true
	return false
