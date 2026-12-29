## Полоска здоровья героя сегментами. Атрибут панелей боя, не меню.
## Создаёт hud_vitals_view.gd. Каждый кадр hud.gd пишет ratio, low, flash, blink.
## Док: docs/IMPLEMENTED.md › Оружие
extends Control

## Доля здоровья от нуля до единицы.
var ratio: float = 1.0
## Здоровье низкое: сегменты красные и мигают.
var low: bool = false
## Остаток вспышки после урона.
var flash: float = 0.0
## Фаза мигания низкого здоровья.
var blink: float = 1.0


## Рисует здоровье сегментами. Низкое мигает. После удара — светлая вспышка.
func _draw() -> void:
	var segments := 10
	var gap := 3.0
	var width := (size.x - gap * float(segments - 1)) / float(segments)
	if width <= 0.0:
		return
	var filled := int(ceil(ratio * float(segments) - 0.001))
	for index: int in segments:
		var ink := Color(0.16, 0.17, 0.2)
		if index < filled:
			ink = Color(0.95, 0.28, 0.24) if low else Color(0.4, 0.9, 0.55)
			if low:
				ink.a = 0.45 + 0.55 * blink
		draw_rect(Rect2(float(index) * (width + gap), 0.0, width, size.y), ink)
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.85, 0.85, flash * 1.4))
