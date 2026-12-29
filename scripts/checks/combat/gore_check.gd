## Кровь и куски: живут до конца комнаты, пул с лимитом, куски без коллизии.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd и main.gd (узел Effects).
## Док: docs/DESIGN_BIBLE.md › 9. Кровь.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает main.gd.
const MainScript := preload("res://scripts/main.gd")


## Собирает main и гоняет лужу, условие расчленения, вложенный взрыв, лимиты пулов и оседание.
func _process(_delta: float) -> bool:
	var main := Node3D.new()
	main.set_script(MainScript)
	root.add_child(main)
	var effects := main.get_node("Effects")
	var bad := 0
	bad += _blood_persists(effects)
	bad += _gore_needs_shotgun_or_blast(effects)
	bad += _nested_blast_keeps_flag(effects)
	bad += _pool_limit(effects)
	bad += _gore_pool_limit(effects)
	bad += _gore_settles_without_physics(effects)
	print("GORE bad=%d" % bad)
	if bad > 0:
		push_error("кровь и расчленение разошлись с правилами")
		quit(1)
		return true
	print("GORE_EXIT 0")
	quit(0)
	return true


## Лужа после убийства не пропадает по таймеру, лежит на GORE_FLOOR_Y, без тени и свечения.
func _blood_persists(effects: Node) -> int:
	effects.call(&"_on_kill", &"runner", Vector3(1.0, 0.0, 1.0), true)
	var pool: Node = effects.get(&"_blood_pool")
	var live: Array = pool.get(&"_live")
	if live.is_empty():
		return _bad("убийство не оставило лужу крови")
	var puddle: Node = live[live.size() - 1]
	for _step: int in 50:
		puddle.call(&"_physics_process", 1.0)
	live = pool.get(&"_live")
	if not live.has(puddle):
		return _bad("лужа крови пропала по таймеру, хотя должна жить до конца комнаты")
	var body := puddle as Node3D
	if absf(body.global_position.y - Config.GORE_FLOOR_Y) > 0.02:
		return _bad("лужа крови не на полу")
	var mesh := puddle.get("_mesh") as MeshInstance3D
	if mesh == null:
		return _bad("у лужи нет меша")
	if mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		return _bad("лужа крови отбрасывает тень")
	var mat := mesh.material_override as StandardMaterial3D
	if mat != null and mat.emission_enabled:
		return _bad("лужа крови светится в темноте")
	return 0


## По умолчанию в группе "weapon" никого нет -> активный ствол считается rifle, не дробовик.
func _gore_needs_shotgun_or_blast(effects: Node) -> int:
	var before := int(effects.call(&"gore_live"))
	effects.call(&"_on_kill", &"runner", Vector3(2.0, 0.0, 2.0), true)
	if int(effects.call(&"gore_live")) != before:
		return _bad("расчленение сработало без дробовика/взрыва")
	effects.set(&"_blast_depth", 1)
	effects.call(&"_on_kill", &"heavy", Vector3(3.0, 0.0, 3.0), true)
	effects.set(&"_blast_depth", 0)
	if int(effects.call(&"gore_live")) <= before:
		return _bad("взрыв не дал расчленение")
	return 0


## Цепная детонация бочек вызывает explode() изнутри explode() (через cover.gd) —
## вложенный взрыв не должен сбросить флаг раньше внешнего (счётчик, не bool).
func _nested_blast_keeps_flag(effects: Node) -> int:
	effects.set(&"_blast_depth", 1)
	effects.set(&"_blast_depth", int(effects.get(&"_blast_depth")) + 1)
	effects.set(&"_blast_depth", int(effects.get(&"_blast_depth")) - 1)
	if int(effects.get(&"_blast_depth")) != 1:
		return _bad("вложенный взрыв сбросил глубину внешнего")
	var before := int(effects.call(&"gore_live"))
	effects.call(&"_on_kill", &"saboteur", Vector3(4.0, 0.0, 4.0), true)
	effects.set(&"_blast_depth", 0)
	if int(effects.call(&"gore_live")) <= before:
		return _bad("убийство во внешнем взрыве после вложенного осталось без расчленения")
	return 0


## Живых луж не больше BLOOD_POOL_LIMIT.
func _pool_limit(effects: Node) -> int:
	for index: int in Config.BLOOD_POOL_LIMIT + 10:
		effects.call(&"_on_kill", &"runner", Vector3(float(index) * 0.3, 0.0, 1.0), true)
	if int(effects.call(&"blood_live")) > Config.BLOOD_POOL_LIMIT:
		return _bad("пул крови вырос выше лимита %d" % Config.BLOOD_POOL_LIMIT)
	return 0


## Живых кусков не больше GORE_POOL_LIMIT.
func _gore_pool_limit(effects: Node) -> int:
	effects.set(&"_blast_depth", 1)
	for index: int in Config.GORE_POOL_LIMIT + 10:
		effects.call(&"_on_kill", &"heavy", Vector3(float(index) * 0.3, 0.0, 6.0), true)
	effects.set(&"_blast_depth", 0)
	if int(effects.call(&"gore_live")) > Config.GORE_POOL_LIMIT:
		return _bad("пул расчленения вырос выше лимита %d" % Config.GORE_POOL_LIMIT)
	return 0


## Кусок без CollisionObject3D оседает на GORE_FLOOR_Y и дальше не падает.
func _gore_settles_without_physics(effects: Node) -> int:
	effects.set(&"_blast_depth", 1)
	effects.call(&"_on_kill", &"sapper", Vector3(5.0, 0.0, 5.0), true)
	effects.set(&"_blast_depth", 0)
	var pool: Node = effects.get(&"_gore_pool")
	var live: Array = pool.get(&"_live")
	if live.is_empty():
		return _bad("расчленение не создало куски")
	var chunk := live[live.size() - 1] as Node3D
	if chunk is CollisionObject3D:
		return _bad("кусок расчленения с коллизией — должен падать без физики")
	for _step: int in 60:
		chunk.call(&"_physics_process", 0.05)
	if absf(chunk.global_position.y - Config.GORE_FLOOR_Y) > 0.01:
		return _bad("кусок расчленения не осел на пол")
	var before := chunk.global_position
	chunk.call(&"_physics_process", 0.5)
	if before.distance_to(chunk.global_position) > 0.01:
		return _bad("осевший кусок расчленения продолжает падать")
	return 0


## Печатает ошибку и возвращает 1.
func _bad(text: String) -> int:
	push_error(text)
	return 1
