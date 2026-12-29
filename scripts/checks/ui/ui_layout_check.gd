## Раскладка боя в тестовых окнах: безопасная зона, без пересечений, без обрезки.
## Проверка, в игру не входит. Читает hud.gd и config.gd.
## Док: docs/IMPLEMENTED.md › Оружие; docs/CODE_GUIDE.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает hud.gd.
const HudScript := preload("res://scripts/ui/hud/hud.gd")

## Панель боя стенда.
var _hud: CanvasLayer
## Служебное поле стенда проверки.
var _case := 0
## Шаг прогона.
var _phase := 0
## Число ошибок.
var _bad := 0
## Служебное поле стенда проверки.
var _scales: Array[float] = [0.8, 1.0, 1.5]
## Служебное поле стенда проверки.
var _modes: Array[String] = ["on", "off"]
## Служебное поле стенда проверки.
var _frames := 0


## Ждёт сцену и сверяет раскладку боя в тестовых окнах.
func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 400:
		push_error("раскладка не закончилась")
		quit(1)
		return true
	if _hud == null:
		_hud = HudScript.new()
		root.add_child(_hud)
		return false
	var sizes := Config.ui_test_sizes()
	var total := sizes.size() * _scales.size() * _modes.size()
	if _case >= total:
		print("UI bad=%d" % _bad)
		if _bad > 0:
			push_error("раскладка боя не сошлась")
			quit(1)
			return true
		print("UI_EXIT 0")
		quit(0)
		return true
	var size := sizes[_case / (_scales.size() * _modes.size())]
	var rest := _case % (_scales.size() * _modes.size())
	var scale := _scales[rest / _modes.size()]
	var mode := _modes[rest % _modes.size()]
	if _phase == 0:
		_hud.call(&"preview", Vector2(size), scale, mode)
		_phase = 1
		return false
	_bad += _check(size, scale, mode)
	_phase = 0
	_case += 1
	return false


## Зоны панель боя внутри безопасной рамки и без пересечений.
func _check(size: Vector2i, scale: float, mode: String) -> int:
	var view := Vector2(size)
	var state := 0 if mode == "off" else 2
	var box: Dictionary = HudScript.measure(view, scale, state)
	var margin := float(box["margin"])
	var safe := Rect2(margin, margin, view.x - margin * 2.0, view.y - margin * 2.0)
	var center: Rect2 = box["center"]
	var zones: Array[Rect2] = []
	var names: PackedStringArray = []
	var bad := 0
	bad += _walk(_hud, safe, center, zones, names, mode)
	for index: int in zones.size():
		for other: int in range(index + 1, zones.size()):
			if zones[index].intersects(zones[other]):
				bad += 1
				print("%s %s пересекает %s" % [_tag(size, scale, mode), names[index], names[other]])
	bad += _side_gap(zones, names)
	if bad == 0:
		print("%s ok" % _tag(size, scale, mode))
	return bad


## Зазор между боковыми зонами не меньше порога.
func _side_gap(zones: Array[Rect2], names: PackedStringArray) -> int:
	var hints := Rect2()
	var vitals := Rect2()
	var saw_hints := false
	var saw_vitals := false
	for index: int in names.size():
		if names[index] == "hints":
			hints = zones[index]
			saw_hints = true
		elif names[index] == "vitals":
			vitals = zones[index]
			saw_vitals = true
	if not saw_hints or not saw_vitals:
		return 0
	if hints.intersects(vitals):
		print("подсказки пересекают шкалу")
		return 1
	var gap := vitals.position.y - hints.end.y
	if hints.position.y > vitals.position.y:
		gap = hints.position.y - vitals.end.y
	if gap < 6.0:
		print("подсказки слишком близко к шкале %.1f" % gap)
		return 1
	return 0


## Подпись окна, масштаба и режима для печати.
func _tag(size: Vector2i, scale: float, mode: String) -> String:
	return "%dx%d x%.1f %s" % [size.x, size.y, scale, mode]


## Обходит элементы управления и ловит выход за рамку.
func _walk(
	node: Node,
	safe: Rect2,
	center: Rect2,
	zones: Array[Rect2],
	names: PackedStringArray,
	mode: String,
) -> int:
	var bad := 0
	if node is Control and (node as CanvasItem).is_visible_in_tree():
		var control := node as Control
		if (
			control.mouse_filter != Control.MOUSE_FILTER_IGNORE
			and not control.has_meta(&"hud_press")
		):
			bad += 1
			print("мышь %s" % control.name)
		if control.has_meta(&"hud_zone"):
			var rect := control.get_global_rect()
			var zone := String(control.get_meta(&"hud_zone"))
			if mode == "off" and zone == "hints":
				bad += 1
				print("подсказки видны в режиме выкл")
			if rect.size.x > 1.0 and rect.size.y > 1.0 and not safe.encloses(rect):
				bad += 1
				print("за краем %s %s" % [zone, rect])
			if zone == "weapon" or zone == "vitals" or zone == "hints":
				if rect.intersects(center):
					bad += 1
					print("центр занят %s" % zone)
			zones.append(rect)
			names.append(zone)
		if node is Label:
			var label := node as Label
			if label.text != "" and label.get_minimum_size().y > label.size.y + 2.0:
				bad += 1
				print("обрезано по высоте «%s»" % label.text.substr(0, 24))
			if (
				label.autowrap_mode == TextServer.AUTOWRAP_OFF
				and label.get_minimum_size().x > label.size.x + 2.0
			):
				bad += 1
				print("обрезано по ширине «%s»" % label.text.substr(0, 24))
	for child: Node in node.get_children():
		bad += _walk(child, safe, center, zones, names, mode)
	return bad
