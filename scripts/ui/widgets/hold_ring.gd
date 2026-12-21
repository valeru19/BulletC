## Кольцо удержания: дуга показывает, сколько ещё держать R.
## Док: docs/IMPLEMENTED.md › Оружие
## Экран. Тексты — text_ru.gd, рисует shell.gd.
extends Control

var ratio: float = 0.0


## Дуга удержания R или отката кувырка.
func _draw() -> void:
	if ratio <= 0.0:
		return
	draw_arc(size * 0.5, 16.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 28, Color(0.95, 0.78, 0.28), 3.0)
