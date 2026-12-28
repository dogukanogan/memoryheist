shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0);
uniform float life = 1.0;
uniform float fade = 1.0;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	float swirl = 0.5 + 0.5 * sin(p.y * 13.0 + sin(p.x * 9.0 + TIME) * 1.8 + TIME * 0.7);
	vec3 film = 0.5 + 0.5 * cos(6.28 * (swirl * 0.35 + rim * 0.6 + vec3(0.0, 0.33, 0.67)));
	vec3 vivid = tint * (rim * 1.5 + 0.05) + film * rim * 0.28;
	ALBEDO = mix(vec3(0.20, 0.20, 0.26) * (rim * 0.9 + 0.03), vivid, life) * fade;
}
