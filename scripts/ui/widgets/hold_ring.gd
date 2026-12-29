## Дуга у курсора: доля удержания перезарядки. Атрибут панелей боя.
## Создаёт hud_view.gd. Каждый кадр hud.gd пишет ratio из hold_ratio ствола.
## Док: docs/IMPLEMENTED.md › Оружие
extends Control

## Доля заполнения дуги от нуля до единицы.
var ratio: float = 0.0


## Рисует дугу, если ratio больше нуля.
func _draw() -> void:
	if ratio <= 0.0:
		return
	draw_arc(size * 0.5, 16.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 28, Color(0.95, 0.78, 0.28), 3.0)
