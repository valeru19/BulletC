## Данные деградации укрытия: цвет и масштаб от hp, смерть без полоски HUD.
## Док: docs/IMPLEMENTED.md. Проверка, в игру не входит
## Путеводитель: docs/CODE_GUIDE.md.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const CoverScript := preload("res://scripts/world/cover.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var bad := 0
	bad += _degrade()
	bad += _break()
	bad += _no_bar()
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
	print("COVER degrade color=%s scale=%.3f cracks=%s" % [str(mat.albedo_color), mesh.scale.x, str(cracked)])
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
	print("COVER break queued=%s hp=%d" % [str(cover.is_queued_for_deletion()), int(cover.get(&"hp"))])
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


func _make() -> Node:
	var cover := StaticBody3D.new()
	cover.set_script(CoverScript)
	cover.set(&"material_id", &"concrete")
	root.add_child(cover)
	return cover


func _bad(text: String) -> int:
	push_error(text)
	return 1
