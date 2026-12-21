## Полоска пластин. Число клеток — сколько пластин игрок может носить.
## Док: docs/IMPLEMENTED.md › Оружие
## Экран. Тексты — text_ru.gd, рисует shell.gd.
extends Control

var filled: int = 0
var slots: int = 3


## Пластины: клеток столько, сколько можно носить.
func _draw() -> void:
	var count := maxi(1, slots)
	var gap := 3.0
	var width := (size.x - gap * float(count - 1)) / float(count)
	if width <= 0.0:
		return
	for index: int in count:
		var ink := Color(0.16, 0.18, 0.22)
		if index < filled:
			ink = Color(0.55, 0.78, 0.95)
		draw_rect(Rect2(float(index) * (width + gap), 0.0, width, size.y), ink)
