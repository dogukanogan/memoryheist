shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.8, 0.3);
uniform float strength = 1.0;
void fragment() {
	float side = pow(abs(dot(NORMAL, VIEW)), 2.2);
	float fade = pow(UV.y, 1.7);
	ALBEDO = tint * side * fade * strength * (0.85 + 0.15 * sin(UV.y * 30.0 + TIME * 3.0));
}
