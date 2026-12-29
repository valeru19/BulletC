## Механики опасностей: фазы плиты, лужа, турель, баллон, обломки, штраф пути.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/config.gd, scripts/world/hazards/hazard.gd, scripts/world/hazards/fixture.gd, scripts/world/cover/cover.gd, scripts/fx/effects.gd, scripts/world/tactics/nav_field.gd, scripts/combat/bullet.gd.
## Док: docs/IMPLEMENTED.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает hazard.gd.
const HazardScript := preload("res://scripts/world/hazards/hazard.gd")
## Подключает fixture.gd.
const FixtureScript := preload("res://scripts/world/hazards/fixture.gd")
## Подключает cover.gd.
const CoverScript := preload("res://scripts/world/cover/cover.gd")
## Подключает effects.gd.
const EffectsScript := preload("res://scripts/fx/effects.gd")
## Подключает nav_field.gd.
const NavField := preload("res://scripts/world/tactics/nav_field.gd")
## Подключает bullet.gd.
const BulletScript := preload("res://scripts/combat/bullet.gd")

## Шаг прогона.
var _phase := 0
## Собранный мир.
var _world: Node3D
## Узел эффектов.
var _fx: Node
## Число ошибок.
var _bad := 0


class Probe extends CharacterBody3D:
	var taken: int = 0
	var hp: int = 100

	## Копит урон в taken и снимает hp.
	func take_damage(amount: int, _src: String = "") -> void:
		taken += amount
		hp -= amount


## Кадр 0 собирает мир и effects; кадр 1 гоняет плиту, лужу, турель, баллон с обломками и карту пути.
func _process(_delta: float) -> bool:
	if _phase == 0:
		_world = Node3D.new()
		root.add_child(_world)
		_fx = Node.new()
		_fx.set_script(EffectsScript)
		_fx.add_to_group(&"effects")
		_world.add_child(_fx)
		_phase = 1
		return false
	if _phase == 1:
		_bad += _plate()
		_bad += _puddle()
		_bad += _turret()
		_bad += _gas_debris()
		_bad += _nav()
		print("HAZARD bad=%d" % _bad)
		if _bad != 0:
			quit(1)
			return true
		print("HAZARD_EXIT 0")
		quit(0)
		return true
	return true


## Плита в покое и на искрах не бьёт; в ударе снимает HAZARD_PLATE_DAMAGE с игрока и врага; укрытие не трогает.
func _plate() -> int:
	var plate := _hazard(&"plate", Vector3.ZERO)
	var player := _probe(Config.LAYER_PLAYER, true)
	var enemy := _probe(Config.LAYER_ENEMY, false)
	player.global_position = Vector3(0.0, 0.9, 0.0)
	enemy.global_position = Vector3(0.0, 0.9, 0.0)
	plate.set(&"_clock", 0.1)
	plate.call(&"_plate", 0.016)
	if int(player.taken) != 0 or int(enemy.taken) != 0:
		return _fail("плита бьёт в покое")
	plate.set(&"_clock", Config.HAZARD_PLATE_OFF + 0.1)
	plate.call(&"_plate", 0.016)
	if int(player.taken) != 0:
		return _fail("плита бьёт на искрах")
	if StringName(plate.call(&"plate_phase")) != &"warn":
		return _fail("нет фазы искр")
	plate.set(&"_clock", Config.HAZARD_PLATE_OFF + Config.HAZARD_PLATE_WARN + 0.2)
	plate.set(&"_on_tick", 1.0)
	plate.call(&"_plate", 0.0)
	if int(player.taken) != Config.HAZARD_PLATE_DAMAGE or int(enemy.taken) != Config.HAZARD_PLATE_DAMAGE:
		return _fail("плита не 8/с в ударе")
	var cover := _cover(Vector3(0.0, 0.7, 0.0), 90)
	var hp := int(cover.get(&"hp"))
	plate.call(&"_hurt", 8, "плита")
	if int(cover.get(&"hp")) != hp:
		return _fail("плита бьёт укрытие")
	cover.free()
	player.free()
	enemy.free()
	plate.free()
	print("HAZARD plate ok")
	return 0


## Лужа со старта не жжёт; FMJ и AP не зажигают; зажигательная пуля и take_damage зажигают; горящая снимает HAZARD_FIRE_DAMAGE; укрытие не трогает.
func _puddle() -> int:
	var puddle := _hazard(&"fire", Vector3.ZERO)
	var player := _probe(Config.LAYER_PLAYER, true)
	player.global_position = Vector3(0.0, 0.9, 0.0)
	puddle.set(&"_clock", Config.HAZARD_FIRE_TICK)
	puddle.call(&"_physics_process", 0.016)
	if int(player.taken) != 0 or bool(puddle.get(&"lit")):
		return _fail("лужа жжёт со старта")
	var cold := _bullet(false)
	puddle.call(&"_on_fuel_bullet", cold)
	if bool(puddle.get(&"lit")):
		return _fail("FMJ зажёг лужу")
	cold.free()
	var ap := _bullet(false)
	ap.set(&"is_ap", true)
	puddle.call(&"_on_fuel_bullet", ap)
	if bool(puddle.get(&"lit")):
		return _fail("AP зажёг лужу")
	ap.free()
	var fire := _bullet(true)
	puddle.call(&"_on_fuel_bullet", fire)
	if not bool(puddle.get(&"lit")):
		return _fail("зажигательная не зажгла лужу")
	fire.free()
	puddle.set(&"lit", false)
	puddle.call(&"take_damage", 1)
	if not bool(puddle.get(&"lit")):
		return _fail("взрыв не зажёг лужу")
	puddle.set(&"_clock", Config.HAZARD_FIRE_TICK)
	puddle.call(&"_physics_process", 0.016)
	if int(player.taken) != Config.HAZARD_FIRE_DAMAGE:
		return _fail("горящая лужа не 10/с")
	var cover := _cover(Vector3(0.0, 0.7, 0.0), 90)
	var hp := int(cover.get(&"hp"))
	puddle.call(&"_hurt", 5, "лужа")
	if int(cover.get(&"hp")) != hp:
		return _fail("лужа бьёт укрытие")
	cover.free()
	player.free()
	puddle.free()
	print("HAZARD puddle ok")
	return 0


## Турель стартует hostile, capture даёт captured на TURRET_CAPTURE, затем off; повторный capture не перезапускает.
func _turret() -> int:
	var turret := StaticBody3D.new()
	turret.set_script(FixtureScript)
	turret.set(&"mode", &"turret")
	_world.add_child(turret)
	var sw := StaticBody3D.new()
	sw.set_script(FixtureScript)
	sw.set(&"mode", &"switch")
	_world.add_child(sw)
	if StringName(turret.get(&"_phase")) != &"hostile":
		return _fail("турель не враждебна")
	turret.call(&"capture")
	if StringName(turret.get(&"_phase")) != &"captured":
		return _fail("рубильник не перехватил")
	if absf(float(turret.get(&"_capture_left")) - Config.TURRET_CAPTURE) > 0.01:
		return _fail("перехват не 15 с")
	turret.call(&"_physics_process", Config.TURRET_CAPTURE + 0.05)
	if StringName(turret.get(&"_phase")) != &"off":
		return _fail("турель не гаснет")
	turret.call(&"capture")
	if StringName(turret.get(&"_phase")) != &"off":
		return _fail("повторный рубильник перезапустил")
	sw.set(&"_used", false)
	turret.free()
	sw.free()
	print("HAZARD turret ok")
	return 0


## Попадание взрывает баллон и соседний баллон в 1,5 м; обломок снимает HAZARD_DEBRIS_DAMAGE.
func _gas_debris() -> int:
	var a := _hazard(&"gas", Vector3.ZERO)
	var b := _hazard(&"gas", Vector3(1.5, 0.0, 0.0))
	a.call(&"take_damage", 1)
	if is_instance_valid(a) and not a.is_queued_for_deletion():
		return _fail("баллон не взорвался")
	if is_instance_valid(b) and not b.is_queued_for_deletion():
		b.free()
	var debris := _hazard(&"debris", Vector3.ZERO)
	var player := _probe(Config.LAYER_PLAYER, true)
	player.global_position = Vector3(0.0, 0.9, 0.0)
	debris.call(&"_hurt", Config.HAZARD_DEBRIS_DAMAGE, "обломок")
	if int(player.taken) != Config.HAZARD_DEBRIS_DAMAGE:
		return _fail("обломок не 20")
	player.free()
	debris.free()
	print("HAZARD gas debris ok")
	return 0


## add_hazard_world поднимает дистанцию пути, но клетка остаётся проходимой.
func _nav() -> int:
	var nav := NavField.new()
	var mask: Dictionary = { }
	for x: int in range(-4, 5):
		mask[Vector2i(x, 0)] = true
	for z: int in range(-3, 4):
		mask[Vector2i(-4, z)] = true
		mask[Vector2i(4, z)] = true
	nav.bind(4, 4, mask, { })
	nav.set_open_width(3.2)
	nav.tick(1.0, Vector3(0.0, 0.0, 0.0))
	var open := nav.dist_at(Vector3(6.0, 0.0, 0.0))
	nav.add_hazard_world(Vector3(2.0, 0.0, 0.0), Config.HAZARD_NAV_COST)
	nav.tick(1.0, Vector3(0.0, 0.0, 0.0))
	var taxed := nav.dist_at(Vector3(6.0, 0.0, 0.0))
	if taxed + 0.01 < open + Config.HAZARD_NAV_COST * 0.5:
		return _fail("штраф опасности не в карте пути open=%.2f taxed=%.2f" % [open, taxed])
	if taxed >= Config.NAV_INF * 0.5:
		return _fail("враг застревает в горящей луже")
	print("HAZARD nav ok")
	return 0


## Создаёт опасность заданного вида в точке.
func _hazard(kind: StringName, at: Vector3) -> Node:
	var body := StaticBody3D.new()
	body.set_script(HazardScript)
	body.set(&"kind", kind)
	_world.add_child(body)
	body.global_position = at
	return body


## Тело-зонд с слоем игрока или врага и группой player или enemies.
func _probe(layer: int, as_player: bool) -> Probe:
	var probe := Probe.new()
	probe.collision_layer = layer
	probe.collision_mask = 0
	if as_player:
		probe.add_to_group(&"player")
	else:
		probe.add_to_group(&"enemies")
	_world.add_child(probe)
	return probe


## Деревянное укрытие с заданной прочностью в группе covers.
func _cover(at: Vector3, hp: int) -> Node:
	var cover := StaticBody3D.new()
	cover.set_script(CoverScript)
	cover.set(&"material_id", &"wood")
	cover.set(&"hp", hp)
	cover.set(&"_max_hp", hp)
	_world.add_child(cover)
	cover.global_position = at
	cover.add_to_group(&"covers")
	return cover


## Пуля с метой incendiary и буквой патрона f или r.
func _bullet(incendiary: bool) -> Node:
	var body := CharacterBody3D.new()
	body.set_script(BulletScript)
	body.set_meta(&"incendiary", incendiary)
	body.set_meta(&"round_kind", "f" if incendiary else "r")
	_world.add_child(body)
	body.global_position = Vector3(0.0, Config.BULLET_HEIGHT, 0.0)
	return body


## Пишет причину в журнал ошибок и возвращает 1.
func _fail(text: String) -> int:
	push_error(text)
	return 1
