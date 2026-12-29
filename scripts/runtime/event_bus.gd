## Шина сцены: убийство, попадание, выстрел. Сначала меняется игра, потом сигнал. Подписчик не обязателен.
## Не считает урон. Панели боя и effects.gd слушают. Причины смены Средств: kill (уничтожение), shop (пункт снабжения), reload_hold (долгая перезарядка).
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends Node

## Противник убит: вид, точка, удар бронебойным.
signal enemy_killed(kind: StringName, position: Vector3, by_ap: bool)
## Попадание: жертва, источник, точка, урон.
signal entity_hit(victim: StringName, source: StringName, position: Vector3, damage: int)
## Выстрел: бронебойный или нет, точка дула, направление.
signal shot_fired(is_ap: bool, position: Vector3, direction: Vector3)
## Укрытие сломано в точке.
signal cover_destroyed(position: Vector3)
## Запас патронов изменился: дельта, остаток, причина.
signal reserve_changed(delta: int, reserve_after: int, reason: StringName)


## Встаёт в группу bus. Сигналы: выстрел, попадание, убийство, сломанное укрытие.
func _ready() -> void:
	add_to_group(&"bus")
