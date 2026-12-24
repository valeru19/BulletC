## Дуга на HUD: сколько ещё держать R до полной обоймы, отдельно откат уклонения. Атрибут HUD.
## Док: docs/IMPLEMENTED.md › Оружие
extends Control

var ratio: float = 0.0


## Дуга удержания R или отката кувырка.
func _draw() -> void:
	if ratio <= 0.0:
		return
	draw_arc(size * 0.5, 16.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 28, Color(0.95, 0.78, 0.28), 3.0)
