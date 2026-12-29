## Укрытие: трещины без смены масштаба, обломки без коллизии, удары 90/180/360/600, огонь, бочка, заряд.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/config.gd, scripts/data/catalog.gd, scripts/world/cover/cover.gd, scripts/combat/harm.gd, scripts/fx/effects.gd, scripts/world/hazards/charge.gd.
## Док: docs/IMPLEMENTED.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает cover.gd.
const CoverScript := preload("res://scripts/world/cover/cover.gd")
## Подключает harm.gd (расчёт урона).
const Harm := preload("res://scripts/combat/harm.gd")
## Подключает effects.gd.
const EffectsScript := preload("res://scripts/fx/effects.gd")
## Подключает charge.gd (заряд опасности).
const ChargeScript := preload("res://scripts/world/hazards/charge.gd")

## Прогон уже запущен.
var _ran := false


## Один раз гоняет случаи прочности укрытия и выходит.
func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var bad := 0
	bad += _degrade()
	bad += _break()
	bad += _no_bar()
	bad += _scale()
	bad += _pellets()
	bad += _burn()
	bad += _once()
	bad += _smash()
	bad += _charge()
	bad += _prop()
	print("COVER bad=%d" % bad)
	if bad != 0:
		quit(1)
		return true
	print("COVER_EXIT 0")
	quit(0)
	return true


## При 50 прочности масштаб модели тот же, состояние cracked, на меше есть накладка Crack.
func _degrade() -> int:
	var cover := _make()
	cover.call(&"restore", 100)
	var mesh: MeshInstance3D = cover.get("_mesh")
	var mat: StandardMaterial3D = cover.get("_material")
	if mesh == null or mat == null:
		cover.free()
		return _bad("нет сетки или материала")
	var intact: Color = mat.albedo_color
	var full_scale: Vector3 = mesh.scale
	cover.call(&"take_damage", 50)
	if int(cover.get(&"hp")) != 50:
		cover.free()
		return _bad("прочность не 50")
	if mesh.scale != full_scale or not mesh.scale.is_equal_approx(Vector3.ONE):
		cover.free()
		return _bad("масштаб модели изменился")
	var state: StringName = cover.call(&"damage_state")
	if state != &"cracked":
		cover.free()
		return _bad("при 50% нет трещины")
	var cracked := false
	for child in cover.get_children():
		if String(child.name).contains("Crack"):
			cracked = true
	print(
		"COVER degrade color=%s scale=%.3f cracks=%s state=%s"
		% [str(mat.albedo_color), mesh.scale.x, str(cracked), String(state)]
	)
	cover.free()
	if not cracked:
		return _bad("нет накладки трещин")
	return 0


## Ноль прочности ломает обычное укрытие без queue_free и снимает collision_layer.
func _break() -> int:
	var cover := _make()
	cover.call(&"restore", 10)
	cover.call(&"take_damage", 10)
	var gone := int(cover.get(&"hp")) <= 0
	print(
		"COVER break queued=%s hp=%d layer=%d"
		% [str(cover.is_queued_for_deletion()), int(cover.get(&"hp")), cover.collision_layer]
	)
	if not gone:
		cover.free()
		return _bad("при нуле укрытие не ломается")
	if cover.is_queued_for_deletion():
		cover.free()
		return _bad("обычное укрытие не должно queue_free")
	if cover.collision_layer != 0:
		cover.free()
		return _bad("обломки с коллизией")
	cover.free()
	return 0


## У узла укрытия нет ProgressBar.
func _no_bar() -> int:
	var cover := _make()
	var bars := _bars(cover)
	print("COVER bars=%d" % bars)
	cover.free()
	if bars != 0:
		return _bad("у укрытия есть полоска прочности")
	return 0


## Считает ProgressBar у узла и потомков.
func _bars(node: Node) -> int:
	var n := 0
	if node is ProgressBar:
		n += 1
	for child in node.get_children():
		n += _bars(child)
	return n


## Каталог даёт 90/180/360; таблицы ударов ломают укрытие ровно на нужном числе попаданий.
func _scale() -> int:
	if (
		Catalog.cover_hp(&"wood") != 90 or Catalog.cover_hp(&"metal") != 180
		or Catalog.cover_hp(&"concrete") != 360
	):
		return _bad("каталог укрытий не 90/180/360")
	var wood := _hits(
		90,
		[[90, 1], [120, 1], [11, 9], [22, 5], [6, 15], [10, 9], [38, 3], [120, 1], [60, 2]],
	)
	if wood != 0:
		return wood
	var metal := _hits(180, [[90, 2], [120, 2], [11, 17], [120, 2], [60, 3]])
	if metal != 0:
		return metal
	return _hits(360, [[90, 4], [120, 3], [11, 33], [120, 3], [60, 6]])


## Для каждой пары урон/число ударов укрытие живо после need−1 и сломано на need.
func _hits(hp: int, rows: Array) -> int:
	for row: Array in rows:
		var cover := _make()
		cover.call(&"restore", hp)
		var shot: int = int(row[0])
		var need: int = int(row[1])
		for _i: int in need - 1:
			cover.call(&"take_damage", shot)
		if int(cover.get(&"hp")) <= 0:
			cover.free()
			return _bad("укрытие %d сломалось раньше %d ударов по %d" % [hp, need, shot])
		cover.call(&"take_damage", shot)
		var gone := int(cover.get(&"hp")) <= 0
		if not gone:
			cover.free()
			return _bad("укрытие %d живо после %d ударов по %d" % [hp, need, shot])
		cover.free()
	return 0


## Один залп обычной дроби не ломает деревянное укрытие WOOD_HP.
func _pellets() -> int:
	var cover := _make()
	cover.call(&"restore", Config.WOOD_HP)
	cover.call(&"take_damage", Config.SHOTGUN_PELLETS * Config.SHOTGUN_RAW_DAMAGE)
	if int(cover.get(&"hp")) <= 0:
		cover.free()
		return _bad("ящик сломался от одной обычной дроби")
	cover.free()
	return 0


## Поджиг и тик горения прочность укрытия не снимают.
func _burn() -> int:
	var cover := _make()
	cover.call(&"restore", 90)
	Harm.ignite(cover)
	Harm.burn_tick(cover, 1.0)
	if int(cover.get(&"hp")) != 90:
		cover.free()
		return _bad("огонь снял прочность укрытия")
	cover.free()
	return 0


## Бочка взрывается с первого удара, флаг explosive снимается, соседняя бочка тоже уходит в очередь удаления.
func _once() -> int:
	var fx := Node.new()
	fx.set_script(EffectsScript)
	root.add_child(fx)
	var first := _make()
	first.set(&"explosive", true)
	first.set(&"hp", 1)
	first.set(&"_max_hp", 1)
	var second := _make()
	second.set(&"explosive", true)
	second.set(&"hp", 1)
	second.set(&"_max_hp", 1)
	second.global_position = Vector3(1.0, 0.0, 0.0)
	first.call(&"take_damage", 1)
	if not first.is_queued_for_deletion():
		fx.free()
		return _bad("бочка не взорвалась с первого удара")
	if first.get(&"explosive") == true:
		fx.free()
		return _bad("бочка осталась взрывной после детонации")
	if not second.is_queued_for_deletion():
		fx.free()
		second.free()
		return _bad("цепь бочек не дошла")
	fx.free()
	return 0


## COVER_SMASH 180 ломает 90 и 180, на бетоне оставляет 180; BLAST_COVER_DAMAGE снимает 90 с металла и бетона; SIEGE_COVER_MID в config нет.
func _smash() -> int:
	if Config.COVER_SMASH != 180:
		return _bad("COVER_SMASH не 180")
	var source := FileAccess.get_file_as_string("res://scripts/data/config.gd")
	if source.contains("SIEGE_COVER_MID"):
		return _bad("SIEGE_COVER_MID_HP осталась в коде")
	for hp: int in [90, 180]:
		var cover := _make()
		cover.call(&"restore", hp)
		cover.call(&"take_damage", Config.COVER_SMASH)
		var gone := int(cover.get(&"hp")) <= 0
		if not gone:
			cover.free()
			return _bad("smash 180 не сломал укрытие %d" % hp)
		cover.free()
	var stone := _make()
	stone.call(&"restore", 360)
	stone.call(&"take_damage", Config.COVER_SMASH)
	if int(stone.get(&"hp")) != 180:
		stone.free()
		return _bad("smash 180 на бетоне оставил не 180")
	stone.free()
	var metal := _make()
	metal.call(&"restore", 180)
	metal.call(&"take_damage", Config.BLAST_COVER_DAMAGE)
	if int(metal.get(&"hp")) != 90:
		metal.free()
		return _bad("взрыв 90 на металле оставил не 90")
	metal.free()
	var slab := _make()
	slab.call(&"restore", 360)
	slab.call(&"take_damage", Config.BLAST_COVER_DAMAGE)
	if int(slab.get(&"hp")) != 270:
		slab.free()
		return _bad("взрыв 90 на бетоне оставил не 270")
	slab.free()
	return 0


## Заряд диверсанта с life 0 сносит бетон 360 и сам уходит в очередь удаления.
func _charge() -> int:
	var fx := Node.new()
	fx.set_script(EffectsScript)
	root.add_child(fx)
	var cover := _make()
	cover.call(&"restore", 360)
	cover.global_position = Vector3.ZERO
	var charge := Node3D.new()
	charge.set_script(ChargeScript)
	root.add_child(charge)
	charge.set_physics_process(false)
	charge.global_position = Vector3.ZERO
	charge.set(&"life", 0.0)
	charge.call(&"_physics_process", 0.0)
	if is_instance_valid(cover) and int(cover.get(&"hp")) > 0:
		fx.free()
		return _bad("заряд диверсанта не снёс бетон")
	if not charge.is_queued_for_deletion():
		fx.free()
		cover.free()
		return _bad("заряд не снялся после взрыва")
	cover.free()
	fx.free()
	return 0


## Крупный объект 600: smash снимает COVER_SMASH, ноль даёт обломки без коллизии, AP его не проходит.
func _prop() -> int:
	if Catalog.cover_hp(&"rack") != Config.COVER_PROP_HP:
		return _bad("стеллаж не 600")
	var cover := _make()
	cover.set(&"prop", true)
	cover.set(&"ap_pierces", false)
	cover.call(&"restore", Config.COVER_PROP_HP)
	cover.call(&"take_damage", Config.COVER_SMASH)
	if int(cover.get(&"hp")) != Config.COVER_PROP_HP - Config.COVER_SMASH:
		cover.free()
		return _bad("smash 180 на 600 оставил не 420")
	cover.call(&"take_damage", int(cover.get(&"hp")))
	if int(cover.get(&"hp")) > 0 or cover.collision_layer != 0:
		cover.free()
		return _bad("крупный объект не стал обломками")
	if cover.get(&"ap_pierces") == true:
		cover.free()
		return _bad("AP проходит крупный объект")
	cover.free()
	return 0


## Создаёт бетонное укрытие и кладёт его в дерево сцены.
func _make() -> Node:
	var cover := StaticBody3D.new()
	cover.set_script(CoverScript)
	cover.set(&"material_id", &"concrete")
	root.add_child(cover)
	return cover


## Пишет причину в журнал ошибок и возвращает 1.
func _bad(text: String) -> int:
	push_error(text)
	return 1
