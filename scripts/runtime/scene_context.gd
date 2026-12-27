## Контекст сцены: сумка ссылок, не узел дерева и не autoload.
## Главная сцена создаёт один экземпляр, пишет current; при выходе из дерева сбрасывает.
## Поля — атрибуты главной сцены (rig — камера, waves — выпуск групп, flow — ход операции…).
## layout — сетка текущего помещения; arena_seed / preview_salt — код арены и сдвиг превью F4.
## pool — склад пуль; lights_on — рубильник света; floor_material / wall_materials — краска биома.
## world_environment / world_light — небо и направленный свет; glow_base — яркость свечения после качества.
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
var pool: Node
var layout: Dictionary = { }
var arena_seed: int = 0
var preview_salt: int = 0
var lights_on: bool = false
var floor_material: StandardMaterial3D
var wall_materials: Array[StandardMaterial3D] = []
var world_environment: Environment
var world_light: DirectionalLight3D
var glow_base: float = 0.0
