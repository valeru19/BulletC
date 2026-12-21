## Данные деградации укрытия: цвет и масштаб от hp, смерть без полоски HUD.
## Док: docs/IMPLEMENTED.md. Проверка, в игру не входит
## Путеводитель: docs/CODE_GUIDE.md.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const CoverScript := preload("res://scripts/world/cover.gd")
const Harm := preload("res://scripts/combat/harm.gd")
const EffectsScript := preload("res://scripts/fx/effects.gd")
const ChargeScript := preload("res://scripts/world/charge.gd")

var _ran := false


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
	print("COVER bad=%d" % bad)
	if bad != 0:
		quit(1)
		return true
	print("COVER_EXIT 0")
	quit(0)
	return true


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
	if mat.albedo_color.is_equal_approx(intact):
		cover.free()
		return _bad("цвет не сменился при уроне")
	if mesh.scale.is_equal_approx(full_scale):
		cover.free()
		return _bad("масштаб не сменился при уроне")
	var cracked := false
	for child in cover.get_children():
		if String(child.name).to_lower().contains("crack"):
			cracked = true
	print(
		"COVER degrade color=%s scale=%.3f cracks=%s"
		% [str(mat.albedo_color), mesh.scale.x, str(cracked)]
	)
	cover.free()
	if cracked:
		return 0
	print("COVER note=no_crack_mesh awaits_G")
	return 0


func _break() -> int:
	var cover := _make()
	cover.call(&"restore", 10)
	cover.call(&"take_damage", 10)
	var gone := cover.is_queued_for_deletion() or int(cover.get(&"hp")) <= 0
	print(
		"COVER break queued=%s hp=%d" % [str(cover.is_queued_for_deletion()), int(cover.get(&"hp"))]
	)
	if not gone:
		cover.free()
		return _bad("при нуле укрытие не ломается")
	if not cover.is_queued_for_deletion():
		cover.free()
		return _bad("при нуле нет queue_free")
	cover.free()
	return 0


func _no_bar() -> int:
	var cover := _make()
	var bars := _bars(cover)
	print("COVER bars=%d" % bars)
	cover.free()
	if bars != 0:
		return _bad("у укрытия есть полоска прочности")
	return 0


func _bars(node: Node) -> int:
	var n := 0
	if node is ProgressBar:
		n += 1
	for child in node.get_children():
		n += _bars(child)
	return n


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
		var gone := cover.is_queued_for_deletion() or int(cover.get(&"hp")) <= 0
		if not gone:
			cover.free()
			return _bad("укрытие %d живо после %d ударов по %d" % [hp, need, shot])
		cover.free()
	return 0


func _pellets() -> int:
	var cover := _make()
	cover.call(&"restore", Config.WOOD_HP)
	cover.call(&"take_damage", Config.SHOTGUN_PELLETS * Config.SHOTGUN_RAW_DAMAGE)
	if int(cover.get(&"hp")) <= 0:
		cover.free()
		return _bad("ящик сломался от одной обычной дроби")
	cover.free()
	return 0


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
		var gone := cover.is_queued_for_deletion() or int(cover.get(&"hp")) <= 0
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
	if not is_instance_valid(cover) or int(cover.get(&"hp")) != 90:
		fx.free()
		return _bad("заряд диверсанта на бетоне оставил не 90")
	if not charge.is_queued_for_deletion():
		fx.free()
		cover.free()
		return _bad("заряд не снялся после взрыва")
	cover.free()
	fx.free()
	return 0


func _make() -> Node:
	var cover := StaticBody3D.new()
	cover.set_script(CoverScript)
	cover.set(&"material_id", &"concrete")
	root.add_child(cover)
	return cover


func _bad(text: String) -> int:
	push_error(text)
	return 1
