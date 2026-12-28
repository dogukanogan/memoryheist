shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_test_disabled, depth_draw_never, shadows_disabled;
// Thief: glows through walls while a scan holds it. Guard: outline only where a wall hides it.
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform bool hidden_only = false;
uniform vec3 tint : source_color = vec3(1.0, 0.2, 0.5);
uniform float strength = 0.0;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float bands = 0.7 + 0.3 * sin(FRAGCOORD.y * 0.7 + TIME * 14.0);
	float covered = step(FRAGCOORD.z + 0.0004, texture(depth_map, SCREEN_UV).r);
	if (hidden_only) bands = covered;
	ALBEDO = tint * (rim * 1.6 + 0.22) * bands * strength;
}
