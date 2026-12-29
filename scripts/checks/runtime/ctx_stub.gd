## Заглушка контекста сцены для проверок: хозяин, склад добычи, сброс current.
## Проверка, в игру не входит. Создаёт scene_context.gd и при необходимости room_loot.gd.
## Док: scripts/checks/README.md
extends Object

## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")
## Подключает room_loot.gd.
const RoomLoot := preload("res://scripts/world/room/room_loot.gd")


## Создаёт контекст, пишет хозяина и SceneContext.current.
static func make(host: Node3D = null) -> RefCounted:
	var ctx: RefCounted = SceneContext.new()
	ctx.host = host
	SceneContext.current = ctx
	return ctx


## То же, плюс склад добычи room_loot.gd.
static func with_loot(host: Node3D) -> RefCounted:
	var ctx := make(host)
	var bag: RefCounted = RoomLoot.new()
	bag.setup(host)
	ctx.loot = bag
	return ctx


## Сбрасывает SceneContext.current.
static func clear() -> void:
	SceneContext.current = null
