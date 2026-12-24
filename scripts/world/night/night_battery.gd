## Батарея фонаря: расход в темноте, зарядка удержанием C, прерывание уроном. Часть узла Night, не
## отдельная система.
## Аргумент n — ночь. Пороги мигания 20% и 0% — в config.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends RefCounted

const Config := preload("res://scripts/data/config.gd")


## Можно ли стрелять: зарядка фонаря запрещает спуск.
func can_shoot(n: Node) -> bool:
	return not (n.active() and n.charging)


## Множитель шага на зарядке.
func move_mult(n: Node) -> float:
	if n.active() and n.charging:
		return Config.CHARGE_MOVE
	return 1.0


## Доля батареи 0…1.
func battery_ratio(n: Node) -> float:
	if Config.FLASHLIGHT_BATTERY <= 0.0:
		return 0.0
	return clampf(n.battery / Config.FLASHLIGHT_BATTERY, 0.0, 1.0)


## Урон сбивает зарядку, прогресс батареи остаётся. Повтор — только новое нажатие.
func interrupt_charge(n: Node) -> void:
	n.charging = false
	n.charge_need_release = true


## T включает или гасит луч.
func toggle_lamp(n: Node) -> void:
	if not n.active():
		return
	n.lamp_on = not n.lamp_on


func tick_charge(n: Node, delta: float) -> void:
	var held: bool = charge_held(n)
	if n.charge_need_release:
		if not held:
			n.charge_need_release = false
		n.charging = false
		return
	n.charging = held
	if not held:
		return
	n.battery = minf(
		Config.FLASHLIGHT_BATTERY,
		n.battery + (Config.FLASHLIGHT_BATTERY / Config.FLASHLIGHT_CHARGE) * delta,
	)


func charge_held(n: Node) -> bool:
	if n.test_input:
		return n.test_charge_held
	return (
		InputMap.has_action(&"flashlight_charge") and Input.is_action_pressed(&"flashlight_charge")
	)


func tick_battery(n: Node, delta: float) -> void:
	if n.room_lit or n.charging or not n.lamp_on:
		return
	n.battery = maxf(0.0, n.battery - delta)
