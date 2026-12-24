## Минимальный SceneContext для проверок. Не входит в игру.
## Док: scripts/checks/README.md
extends Object

const SceneContext := preload("res://scripts/runtime/scene_context.gd")
const RoomLoot := preload("res://scripts/world/room/room_loot.gd")


static func make(host: Node3D = null) -> RefCounted:
	var ctx: RefCounted = SceneContext.new()
	ctx.host = host
	SceneContext.current = ctx
	return ctx


static func with_loot(host: Node3D) -> RefCounted:
	var ctx := make(host)
	var bag: RefCounted = RoomLoot.new()
	bag.setup(host)
	ctx.loot = bag
	return ctx


static func clear() -> void:
	SceneContext.current = null
