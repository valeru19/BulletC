## Силуэт врага за стеной и высоким укрытием: второй проход материала, без луча на тело.
## Низкое укрытие рисуется поверх (приоритет материала). Неоткрытая комната и осада — выкл.
## Док: docs/IMPLEMENTED.md › Арены
extends RefCounted

const Config := preload("res://scripts/data/config.gd")

const SRC := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, shadows_disabled, cull_back;
uniform vec4 albedo : source_color = vec4(0.4, 0.4, 0.4, 0.42);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float bias = 0.002;
uniform float on = 1.0;
void fragment() {
	if (on < 0.5) {
		discard;
	}
	float scene_z = texture(depth_tex, SCREEN_UV).r;
	float my_z = FRAGCOORD.z;
	if (scene_z <= my_z + bias) {
		discard;
	}
	ALBEDO = albedo.rgb;
	ALPHA = albedo.a;
}
"""


static func attach(mesh: MeshInstance3D, color: Color) -> void:
	if mesh == null:
		return
	var base := mesh.material_override as StandardMaterial3D
	if base == null:
		return
	var sh := Shader.new()
	sh.code = SRC
	var sil := ShaderMaterial.new()
	sil.shader = sh
	sil.set_shader_parameter(&"albedo", _tint(color))
	sil.set_shader_parameter(&"bias", Config.SILHOUETTE_BIAS)
	sil.set_shader_parameter(&"on", 0.0)
	sil.render_priority = 1
	base.next_pass = sil
	mesh.set_meta(&"silhouette", sil)


static func paint(body: Node3D, show: bool) -> void:
	if body == null:
		return
	var color := Color.WHITE
	if body.get(&"color") is Color:
		color = body.get(&"color")
	elif body.get(&"_base_color") is Color:
		color = body.get(&"_base_color")
	for child in body.get_children():
		if not (child is MeshInstance3D):
			continue
		var mesh := child as MeshInstance3D
		if mesh.has_meta(&"fog_keep") or mesh.has_meta(&"night_keep"):
			continue
		var sil: ShaderMaterial = mesh.get_meta(&"silhouette") if mesh.has_meta(&"silhouette") else null
		if sil == null:
			attach(mesh, color)
			sil = mesh.get_meta(&"silhouette") if mesh.has_meta(&"silhouette") else null
		if sil == null:
			continue
		sil.set_shader_parameter(&"on", 1.0 if show else 0.0)
		sil.set_shader_parameter(&"albedo", _tint(color))


static func _tint(color: Color) -> Color:
	var muted := color.darkened(0.35)
	muted.a = Config.SILHOUETTE_ALPHA
	return muted
