## Игрок стенда fsm_trace: группа player и take_damage, без ствола и ввода.
## Проверка, в игру не входит. Зовётся без окна. Читает только поля этого стенда.
## Док: docs/ENEMIES.md.
extends CharacterBody3D

## Здоровье.
var hp: int = 800


## Кладёт тело в группу player и отключает столкновения.
func _ready() -> void:
	add_to_group(&"player")
	collision_layer = 0
	collision_mask = 0
	motion_mode = MOTION_MODE_FLOATING


## Снимает amount с hp.
func take_damage(amount: int, _reason: String = "") -> void:
	hp -= amount
