## Маркер двери появления в осаде на внешней стене. Закрыть нельзя. Атрибут узла Siege, не door.gd
## обычной комнаты.
## Док: docs/GLOSSARY.md; docs/IMPLEMENTED.md › Мир и состояния
extends Node3D

## Помещение, из которого выходит группа.
var room: int = 0


## Столб в проёме внешней стены.
func _ready() -> void:
	add_to_group(&"siege_doors")
	add_to_group(&"siege_shell")
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.2, 2.6, 0.35)
	mesh_node.mesh = mesh
	mesh_node.position = Vector3(0.0, 1.3, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.35, 0.22, 0.12)
	material.emission_enabled = true
	material.emission = Color(0.45, 0.28, 0.1)
	mesh_node.material_override = material
	add_child(mesh_node)
