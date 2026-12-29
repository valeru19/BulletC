## Полоска бронежилета героя синими сегментами. Не старые пластины на один удар.
## Атрибут панелей боя. Создаёт hud_vitals_view.gd, каждый кадр hud.gd пишет ratio.
## Док: docs/IMPLEMENTED.md › Прокачка
extends Control

## Доля брони от нуля до единицы.
var ratio: float = 0.0
## Запасной счётчик заполненных слотов, если ratio пустой.
var filled: int = 0
## Число слотов для запасного счёта.
var slots: int = 3


## Рисует броню сегментами. Пустой пул — тёмные клетки.
func _draw() -> void:
	var segments := 10
	var gap := 3.0
	var width := (size.x - gap * float(segments - 1)) / float(segments)
	if width <= 0.0:
		return
	var part := ratio
	if part <= 0.0 and slots > 0:
		part = float(filled) / float(maxi(1, slots))
	var lit := int(ceil(clampf(part, 0.0, 1.0) * float(segments) - 0.001))
	for index: int in segments:
		var ink := Color(0.14, 0.16, 0.2)
		if index < lit:
			ink = Color(0.42, 0.72, 0.95)
		draw_rect(Rect2(float(index) * (width + gap), 0.0, width, size.y), ink)
