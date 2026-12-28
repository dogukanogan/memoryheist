shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_test_disabled, depth_draw_never, shadows_disabled;
// Shade: glows through walls while a scan holds it. Deniz: outline only where a wall hides him.
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform bool hidden_only = false;
uniform vec3 tint : source_color = vec3(1.0, 0.2, 0.5);
uniform float strength = 0.0;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float bands = 0.7 + 0.3 * sin(FRAGCOORD.y * 0.7 + TIME * 14.0);
	// Only something well in front counts, so the figure's own hood does not.
	vec4 front = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_map, SCREEN_UV).r, 1.0);
	float covered = step(1.2, front.z / front.w - VERTEX.z);
	if (hidden_only) bands = covered;
	ALBEDO = tint * (rim * 1.6 + 0.22) * bands * strength;
}
