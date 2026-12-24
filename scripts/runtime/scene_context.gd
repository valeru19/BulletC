## Живой набор модулей сцены. Один на загрузку, без autoload.
## main создаёт, пишет current, в _exit_tree сбрасывает.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends RefCounted

static var current: RefCounted

var host: Node3D
var rig: RefCounted
var walls: RefCounted
var portals: RefCounted
var loot: RefCounted
var room_run: RefCounted
var fill: RefCounted
var debug: RefCounted
var flow: Node
var waves: Node
var tactics: Node
var player: Node3D
var effects: Node
var hud: Node
var bus: Node
var camera: Camera3D
