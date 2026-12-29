## Заряд диверсанта сносит укрытие рядом; гибель тела заряд не снимает; попадание гасит заряд.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, charge.gd, cover.gd, effects.gd, catalog.gd.
## Док: docs/ENEMIES.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает charge.gd (заряд опасности).
const ChargeScript := preload("res://scripts/world/hazards/charge.gd")
## Подключает cover.gd.
const CoverScript := preload("res://scripts/world/cover/cover.gd")
## Подключает effects.gd.
const EffectsScript := preload("res://scripts/fx/effects.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")


## Гоняет снос укрытий, жизнь заряда после смерти и гашение попаданием.
func _process(_delta: float) -> bool:
	var bad := 0
	bad += _crush()
	bad += _live_after_death()
	bad += _defuse()
	print("SABOTEUR bad=%d" % bad)
	if bad > 0:
		quit(1)
		return true
	print("SABOTEUR_EXIT 0")
	quit(0)
	return true


## Заряд с life 0 сносит укрытия со здоровьем 90, 180 и 360.
func _crush() -> int:
	var fx := Node.new()
	fx.set_script(EffectsScript)
	root.add_child(fx)
	for hp: int in [90, 180, 360]:
		var cover := _cover(hp)
		var charge := Node3D.new()
		charge.set_script(ChargeScript)
		root.add_child(charge)
		charge.set_physics_process(false)
		charge.global_position = Vector3.ZERO
		charge.set(&"life", 0.0)
		charge.call(&"_physics_process", 0.0)
		if is_instance_valid(cover) and int(cover.get(&"hp")) > 0:
			return _fail("заряд не снёс укрытие %d" % hp)
	fx.free()
	return 0


## После смерти диверсанта заряд остаётся в группе charges.
func _live_after_death() -> int:
	var fx := Node.new()
	fx.set_script(EffectsScript)
	root.add_child(fx)
	var row: Dictionary = Catalog.enemies()[&"saboteur"]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", &"saboteur")
	body.set(&"behavior", &"saboteur")
	body.set(&"hp", 1)
	body.set(&"speed", 3.4)
	body.set(&"color", row["color"])
	root.add_child(body)
	body.call(&"_plant", Vector3.ZERO)
	body.call(&"take_damage", 99)
	var left := get_nodes_in_group(&"charges")
	if left.is_empty():
		return _fail("гибель диверсанта сняла заряд")
	fx.free()
	return 0


## take_damage по заряду ставит его в очередь удаления.
func _defuse() -> int:
	var charge := Node3D.new()
	charge.set_script(ChargeScript)
	root.add_child(charge)
	charge.call(&"take_damage", 1)
	if not charge.is_queued_for_deletion():
		return _fail("попадание не гасит заряд")
	return 0


## Ставит бетонное укрытие с прочностью hp в начале координат.
func _cover(hp: int) -> Node:
	var cover := StaticBody3D.new()
	cover.set_script(CoverScript)
	cover.set(&"material_id", &"concrete")
	root.add_child(cover)
	cover.call(&"restore", hp)
	cover.global_position = Vector3.ZERO
	return cover


## Печатает ошибку и возвращает 1.
func _fail(text: String) -> int:
	push_error(text)
	return 1
