## Сигналы принадлежат сцене. Сначала запись в игру, потом сигнал. Слушатель не обязателен.
## Причины reserve_changed: kill, shop, reload_hold.
extends Node

signal enemy_killed(kind: StringName, position: Vector3, by_ap: bool)
signal entity_hit(victim: StringName, source: StringName, position: Vector3, damage: int)
signal shot_fired(is_ap: bool, position: Vector3, direction: Vector3)
signal cover_destroyed(position: Vector3)
signal reserve_changed(delta: int, reserve_after: int, reason: StringName)


func _ready() -> void:
	add_to_group(&"bus")
