## Игрок стенда fsm_trace: группа player и take_damage, без ствола и ввода.
## Проверка, в игру не входит.
extends CharacterBody3D

var hp: int = 800


func _ready() -> void:
	add_to_group(&"player")
	collision_layer = 0
	collision_mask = 0
	motion_mode = MOTION_MODE_FLOATING


func take_damage(amount: int, _reason: String = "") -> void:
	hp -= amount
