shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_test_disabled, depth_draw_never, shadows_disabled, cull_disabled;
uniform vec3 tint : source_color = vec3(0.4, 0.85, 1.0);
uniform float age = 0.0;
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = smoothstep(0.10, 0.0, abs(d - age)) + 0.55 * smoothstep(0.07, 0.0, abs(d - age * 0.62));
	ALBEDO = tint * a * (1.0 - age) * step(d, 1.0) * 1.8;
}
