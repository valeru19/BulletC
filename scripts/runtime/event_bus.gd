## Шина сцены: «убит», «попадание», «выстрел». Сначала меняется игра, потом сигнал. Подписчик не
## обязателен.
## Не считает урон. HUD и эффекты могут слушать. Причины смены Средств: kill, shop, reload_hold.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends Node

signal enemy_killed(kind: StringName, position: Vector3, by_ap: bool)
signal entity_hit(victim: StringName, source: StringName, position: Vector3, damage: int)
signal shot_fired(is_ap: bool, position: Vector3, direction: Vector3)
signal cover_destroyed(position: Vector3)
signal reserve_changed(delta: int, reserve_after: int, reason: StringName)


## Встаёт в группу bus. Сигналы: выстрел, попадание, убийство, сломанное укрытие.
func _ready() -> void:
	add_to_group(&"bus")
