## Заряд диверсанта на полу: мигает, затем сносит укрытия в радиусе. Попадание гасит заряд.
## Узел в группе charges. Ставит поведение диверсанта. Раскладка комнаты заряд не ставит.
## Док: docs/ENEMIES.md
extends Node3D

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")

## Остаток запала в секундах.
var life: float = 0.0


## Собирает заряд диверсанта и зажигает фитиль.
func _ready() -> void:
	add_to_group(&"charges")
	life = Config.SABOTEUR_FUSE
	var mesh_node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.22
	mesh.height = 0.44
	mesh_node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.95, 0.2, 0.1)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.25, 0.1)
	mesh_node.material_override = material
	add_child(mesh_node)


## Попадание гасит заряд, он не взрывается.
func take_damage(_amount: int) -> void:
	queue_free()


## Ждёт фитиль и взрывается, если его не сбили.
func _physics_process(delta: float) -> void:
	life -= delta
	var mesh_node := get_child(0) as MeshInstance3D
	if mesh_node != null:
		mesh_node.visible = fmod(life, 0.2) > 0.08
	if life > 0.0:
		return
	var radius := Config.SABOTEUR_BLAST_RADIUS
	var hit: Array[Node] = []
	for node in get_tree().get_nodes_in_group(&"covers"):
		if not is_instance_valid(node):
			continue
		var cover := node as Node3D
		if cover == null or int(cover.get(&"hp")) <= 0:
			continue
		if global_position.distance_to(cover.global_position) <= radius:
			hit.append(cover)
	var effects := get_tree().get_first_node_in_group(&"effects")
	if effects != null:
		set_meta(&"blast_kind", &"grenade")
		effects.call(&"explode", global_position, self, 0.55)
	for cover: Node in hit:
		if is_instance_valid(cover) and cover.has_method(&"take_damage"):
			cover.call(&"take_damage", maxi(1, int(cover.get(&"hp"))))
	queue_free()
