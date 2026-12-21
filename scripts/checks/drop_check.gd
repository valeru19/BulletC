## С разных врагов падает разное число патронов, и подсказка показывает удар V.
## Док: docs/BALANCE.md › Одна комната. Проверка, в игру не входит
## Путеводитель: docs/CODE_GUIDE.md.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const WeaponScript := preload("res://scripts/combat/weapon.gd")
const Binds := preload("res://scripts/boot/binds.gd")


func _process(_delta: float) -> bool:
	var bad := 0
	bad += _spans()
	bad += _rolls()
	bad += _hint()
	print("DROP bad=%d" % bad)
	if bad > 0:
		push_error("добыча или подсказка разошлись")
		quit(1)
		return true
	print("DROP_EXIT 0")
	quit(0)
	return true


func _spans() -> int:
	var swarm := Config.ammo_span(&"swarm")
	var runner := Config.ammo_span(&"runner")
	var shooter := Config.ammo_span(&"shooter")
	var heavy := Config.ammo_span(&"heavy")
	var boss := Config.ammo_span(&"boss_2")
	if swarm == runner or runner == shooter or shooter == heavy or heavy == boss:
		return _bad("диапазоны добычи совпали")
	if swarm.y >= runner.x or shooter.x <= runner.y or heavy.x <= shooter.y:
		return _bad("диапазоны не растут от роя к стрелку и тяжёлому")
	if Config.ammo_mean(&"runner") < 8:
		return _bad("с налётчика по-прежнему крохи")
	return 0


func _rolls() -> int:
	for kind: StringName in [
		&"swarm",
		&"runner",
		&"shooter",
		&"sniper",
		&"heavy",
		&"elite",
		&"boss_0",
		&"courier",
	]:
		var span := Config.ammo_span(kind)
		for _i: int in 24:
			var rolled := Config.roll_ammo(kind)
			if rolled < span.x or rolled > span.y:
				return _bad("выпало %d вне %s" % [rolled, kind])
	return 0


func _hint() -> int:
	Binds.register()
	var weapon := Node.new()
	weapon.set_script(WeaponScript)
	root.add_child(weapon)
	weapon.set_physics_process(false)
	var hint := String(weapon.call(&"hud_hint"))
	var low := hint.to_lower()
	if not low.contains("рукопаш") or not low.contains("гранат"):
		return _bad("подсказка не говорит про удар и гранату")
	return 0


func _bad(text: String) -> int:
	push_error(text)
	return 1
