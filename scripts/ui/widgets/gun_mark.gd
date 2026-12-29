## Силуэт ствола в слоте панелей боя. Пустой слот серый, пустая обойма красная, выбранный слот подсвечен.
## Атрибут панелей боя. Создаёт hud_weapon_view.gd. Не узел ствола на герое.
## Док: docs/IMPLEMENTED.md › Оружие
extends Control

## Класс ствола для длины ствола и деталей силуэта.
var kind: String = ""
## Слот пустой.
var empty: bool = false
## В стволе нет патронов.
var dry: bool = false
## Этот слот сейчас в руках.
var active: bool = false


## Рисует силуэт ствола. Пустой серый, пустая обойма красная.
func _draw() -> void:
	var ink := Color(0.75, 0.9, 0.95)
	if empty:
		ink = Color(0.38, 0.4, 0.44)
	elif dry:
		ink = Color(0.95, 0.32, 0.26)
	elif active:
		ink = Color(0.45, 1.0, 0.88)
	var w := size.x
	var h := size.y
	var barrel := 0.58
	match kind:
		"revolver":
			barrel = 0.4
		"smg":
			barrel = 0.5
		"rifle":
			barrel = 0.74
		"shotgun":
			barrel = 0.64
		"dmr":
			barrel = 0.8
		"sniper":
			barrel = 0.9
		"machine_gun":
			barrel = 0.7
		"launcher":
			barrel = 0.66
	if kind == "launcher":
		draw_rect(Rect2(w * 0.12, h * 0.3, w * barrel, h * 0.34), ink)
	else:
		draw_rect(Rect2(w * 0.08, h * 0.4, w * barrel, h * 0.16), ink)
	draw_rect(Rect2(w * 0.08, h * 0.52, w * 0.26, h * 0.28), ink)
	if kind == "revolver":
		draw_circle(Vector2(w * 0.36, h * 0.58), h * 0.22, ink)
	if kind == "shotgun":
		draw_rect(Rect2(w * 0.55, h * 0.34, w * 0.16, h * 0.12), ink)
	if kind == "sniper" or kind == "dmr":
		draw_rect(Rect2(w * 0.42, h * 0.2, w * 0.18, h * 0.16), ink)
	if kind == "machine_gun":
		draw_line(Vector2(w * 0.32, h * 0.78), Vector2(w * 0.22, h * 0.98), ink, 2.0)
		draw_line(Vector2(w * 0.32, h * 0.78), Vector2(w * 0.46, h * 0.98), ink, 2.0)
	if active and not empty:
		draw_rect(Rect2(Vector2.ZERO, size), Color(ink.r, ink.g, ink.b, 0.0), false, 1.5)
