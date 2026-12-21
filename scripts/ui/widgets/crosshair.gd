## Прицел. Расходится от разброса и вспыхивает в момент попадания.
## Док: docs/IMPLEMENTED.md › Оружие
## Экран. Тексты — text_ru.gd, рисует shell.gd.
extends Control

var spread: float = 0.0
var drawing: bool = false
var marker: float = 0.0
var marker_rank: int = 0
var marker_color: Color = Color.WHITE


## Прицел. Расходится от разброса, вспыхивает на попадании.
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
