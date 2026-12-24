## Верхние баннеры событий помещения.
## Вызывает владелец из своего тика. Ссылка на HUD — аргумент v.
## Док: docs/IMPLEMENTED.md › Навигация
extends RefCounted

const Config := preload("res://scripts/data/config.gd")


## Баннер события помещения.
func show_event(v: Node, text: String) -> void:
	if text == "":
		v._banners.clear()
		sync(v)
		return
	if not v._banners.is_empty() and String(v._banners.back()["text"]) == text:
		return
	if v._banners.size() >= 2:
		v._banners.pop_front()
	v._banners.append({ "text": text, "age": 0.0 })
	sync(v)


## Доигрывает верхние баннеры.
func tick(v: Node, delta: float) -> void:
	if v._banners.is_empty():
		return
	var keep: Array[Dictionary] = []
	var changed: bool = false
	for index: int in v._banners.size():
		var row: Dictionary = v._banners[index]
		var age: float = float(row["age"]) + delta
		row["age"] = age
		var alpha: float = 1.0
		if age < Config.UI_BANNER_IN:
			alpha = age / Config.UI_BANNER_IN
		elif age > Config.UI_BANNER_HOLD:
			alpha = 1.0 - (age - Config.UI_BANNER_HOLD) / Config.UI_BANNER_IN
		if alpha <= 0.0 and age > Config.UI_BANNER_HOLD:
			changed = true
			continue
		if index < v._banner_nodes.size() and is_instance_valid(v._banner_nodes[index]):
			v._banner_nodes[index].modulate.a = clampf(alpha, 0.0, 1.0)
		keep.append(row)
	v._banners = keep
	if changed:
		sync(v)


## Согласует текст баннеров с помещением.
func sync(v: Node) -> void:
	for label: Label in v._banner_nodes:
		if is_instance_valid(label):
			label.queue_free()
	v._banner_nodes.clear()
	v._banner_host.visible = not v._banners.is_empty()
	for row: Dictionary in v._banners:
		var label: Label = v._make_label(v._font_px)
		label.text = String(row["text"])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v._banner_box.add_child(label)
		v._banner_nodes.append(label)
