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
