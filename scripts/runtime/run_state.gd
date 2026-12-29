## Короткий ответ «стычка ещё идёт» для тел: ходить, стрелять, получать урон.
## Подключать заранее через preload, без class_name. Ход экранов ведёт flow.gd.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends Object

## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Проверка «операция ещё принимает игру». class_name не ставить: на холодном запуске глобальные классы ещё не в кэше.
static func is_running(tree: SceneTree) -> bool:
	if tree == null:
		return true
	if SceneContext.current == null or SceneContext.current.host == null:
		return true
	return bool(SceneContext.current.host.is_running())
