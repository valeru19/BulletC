## Прицел у курсора. Расходится от разброса ствола, вспыхивает при попадании.
## Атрибут панелей боя. Создаёт hud_view.gd, каждый кадр hud.gd пишет spread, drawing, marker.
## Док: docs/IMPLEMENTED.md › Оружие
extends Control

## Разброс ствола: дальше разводит лучи прицела.
var spread: float = 0.0
## Ствол достают: дуга доставания.
var drawing: bool = false
## Остаток маркера попадания.
var marker: float = 0.0
## Сила маркера: обычное попадание, бронебойное, убийство.
var marker_rank: int = 0
## Цвет маркера попадания.
var marker_color: Color = Color.WHITE


## Рисует прицел. Расходится от разброса, вспыхивает на попадании.
func _draw() -> void:
	var center := size * 0.5
	var gap := 5.0 + spread * 16.0
	var ink := Color(0.25, 1.0, 0.86, 0.92)
	draw_line(center + Vector2(-gap - 8.0, 0.0), center + Vector2(-gap, 0.0), ink, 2.0)
	draw_line(center + Vector2(gap, 0.0), center + Vector2(gap + 8.0, 0.0), ink, 2.0)
	draw_line(center + Vector2(0.0, -gap - 8.0), center + Vector2(0.0, -gap), ink, 2.0)
	draw_line(center + Vector2(0.0, gap), center + Vector2(0.0, gap + 8.0), ink, 2.0)
	draw_arc(center, 3.0 + spread * 12.0, 0.0, TAU, 24, ink, 1.2)
	if drawing:
		draw_arc(center, 18.0, -PI * 0.5, PI, 20, Color(0.95, 0.95, 0.95, 0.85), 2.0)
	if marker > 0.0:
		draw_circle(center, 4.0, marker_color)
