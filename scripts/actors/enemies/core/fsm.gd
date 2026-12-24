## Помощник явных состояний врага. Своего _process нет: тело зовёт change/tick.
## enter и exit — по одному разу на смену. Имя в мете state_name для стенда.
## Док: docs/ENEMIES.md › Состояния
extends RefCounted

var id: StringName = &""
var _on_enter: Callable = Callable()
var _on_exit: Callable = Callable()


func bind(enter: Callable, exit: Callable) -> void:
	_on_enter = enter
	_on_exit = exit


## Тело зовёт отсюда каждый свой кадр. Своего _process нет.
func tick(_body: Object, _delta: float) -> void:
	pass


## Смена состояния. Тот же id — ничего. Пустой id не зовёт exit.
func change(body: Object, next: StringName) -> void:
	if next == id:
		return
	if id != &"" and _on_exit.is_valid():
		_on_exit.call(id)
	id = next
	if body != null:
		body.set_meta(&"state_name", String(next))
	if _on_enter.is_valid():
		_on_enter.call(id)
