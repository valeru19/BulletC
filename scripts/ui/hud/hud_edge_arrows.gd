## Стрелки края к врагам за экраном.
## Вызывает владелец из своего тика. Ссылка на HUD — аргумент v.
## Док: docs/DESIGN_BIBLE.md › 8. Боссы
extends RefCounted

const Config := preload("res://scripts/data/config.gd")


## Стрелки к врагам за краем экрана.
func edge_arrows(v: Node) -> void:
	if v._arrows.is_empty():
		var root: Control = v.get_child(0) as Control
		if root == null:
			return
		for _index: int in Config.EDGE_ARROW_COUNT:
			var arrow := Label.new()
			arrow.text = ">"
			arrow.add_theme_font_size_override(&"font_size", 28)
			arrow.add_theme_color_override(&"font_color", Config.TELEGRAPH_LINE)
			arrow.visible = false
			arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(arrow)
			v._arrows.append(arrow)
	if v._tactics == null or not is_instance_valid(v._tactics):
		v._tactics = v.get_tree().get_first_node_in_group(&"tactics")
	if v._tactics == null:
		for arrow: Label in v._arrows:
			arrow.visible = false
		return
	var marks: Array = []
	marks.append_array(v._tactics.call(&"marked", &"sniper"))
	marks.append_array(v._tactics.call(&"marked", &"grenadier"))
	var boss: Variant = v._tactics.call(&"boss_body")
	if boss is Node3D:
		marks.append(boss)
	var camera: Camera3D = v.get_viewport().get_camera_3d()
	var size: Vector2 = v.get_viewport().get_visible_rect().size
	var used: int = 0
	for body: Variant in marks:
		if used >= v._arrows.size() or camera == null or not (body is Node3D):
			break
		var node: Node3D = body as Node3D
		var screen: Vector2 = camera.unproject_position(node.global_position)
		var behind: bool = camera.is_position_behind(node.global_position)
		var inside: bool = (
			not behind and screen.x >= 0.0 and screen.y >= 0.0
			and screen.x <= size.x and screen.y <= size.y
		)
		var arrow: Label = v._arrows[used]
		used += 1
		if inside:
			arrow.visible = false
			continue
		var point: Vector2 = screen
		if behind:
			point = size - screen
		var margin: float = Config.EDGE_ARROW_MARGIN
		point.x = clampf(point.x, margin, size.x - margin)
		point.y = clampf(point.y, margin, size.y - margin)
		arrow.position = point
		arrow.visible = true
	for index: int in range(used, v._arrows.size()):
		v._arrows[index].visible = false
