## Единственная проверка «операция ещё идёт». Подключается через preload.
## Док: docs/IMPLEMENTED.md › Мир и состояния; DECISIONS.md › Папки скриптов
extends Object

## Единственная проверка «операция ещё принимает игру».
## Подключать через preload. class_name не ставить: на холодном запуске
## глобальные классы ещё не в кэше, как и у Config.


static func is_running(tree: SceneTree) -> bool:
	if tree == null:
		return true
	var scene := tree.current_scene
	if scene == null or not scene.has_method(&"is_running"):
		return true
	return bool(scene.call(&"is_running"))
