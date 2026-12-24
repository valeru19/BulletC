## Контекст сцены: сумка ссылок, не узел дерева и не autoload.
## Главная сцена создаёт один экземпляр, пишет current; при выходе из дерева сбрасывает.
## Поля — атрибуты главной сцены (rig — камера, waves — выпуск групп, flow — ход операции…).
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
var night: Node
var player: Node3D
var effects: Node
var hud: Node
var bus: Node
var camera: Camera3D
