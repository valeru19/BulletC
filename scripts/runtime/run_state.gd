## Короткий ответ «стычка ещё идёт» для тел (ходить / стрелять / получать урон).
## preload, без class_name. Не ход экранов (это flow).
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends Object

const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Единственная проверка «операция ещё принимает игру».
## Подключать через preload. class_name не ставить: на холодном запуске
## глобальные классы ещё не в кэше, как и у Config.


static func is_running(tree: SceneTree) -> bool:
	if tree == null:
		return true
	if SceneContext.current == null or SceneContext.current.host == null:
		return true
	return bool(SceneContext.current.host.is_running())
