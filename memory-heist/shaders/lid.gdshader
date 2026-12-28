shader_type spatial;
render_mode cull_disabled;
uniform vec3 tone : source_color = vec3(0.90, 0.60, 0.45);
uniform float open = 1.0;
varying vec3 p;
void vertex() { p = normalize(VERTEX); }
void fragment() {
	float line = mix(-0.62, 0.60, open) - 0.16 * p.x * p.x;
	if (p.y < line) discard;
	float lash = 1.0 - smoothstep(0.05, 0.10, p.y - line);
	ALBEDO = mix(tone, vec3(0.05, 0.025, 0.02), lash);
	ROUGHNESS = 0.5;
	SSS_STRENGTH = 0.2;
}
