## Верхние баннеры событий помещения.
## Вызывает hud.gd из своего кадра. Ссылка на панели боя — аргумент v.
## Док: docs/IMPLEMENTED.md › Навигация
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")


## Баннер события помещения.
func show_event(v: Node, text: String) -> void:
	if text == "":
		v.banners.clear()
		sync(v)
		return
	if not v.banners.is_empty() and String(v.banners.back()["text"]) == text:
		return
	if v.banners.size() >= 2:
		v.banners.pop_front()
	v.banners.append({ "text": text, "age": 0.0 })
	sync(v)


## Доигрывает верхние баннеры.
func tick(v: Node, delta: float) -> void:
	if v.banners.is_empty():
		return
	var keep: Array[Dictionary] = []
	var changed: bool = false
	for index: int in v.banners.size():
		var row: Dictionary = v.banners[index]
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
		if index < v.banner_nodes.size() and is_instance_valid(v.banner_nodes[index]):
			v.banner_nodes[index].modulate.a = clampf(alpha, 0.0, 1.0)
		keep.append(row)
	v.banners = keep
	if changed:
		sync(v)


## Согласует текст баннеров с помещением.
func sync(v: Node) -> void:
	for label: Label in v.banner_nodes:
		if is_instance_valid(label):
			label.queue_free()
	v.banner_nodes.clear()
	v.banner_host.visible = not v.banners.is_empty()
	for row: Dictionary in v.banners:
		var label: Label = v.make_label(v.font_px)
		label.text = String(row["text"])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.banner_box.add_child(label)
		v.banner_nodes.append(label)
