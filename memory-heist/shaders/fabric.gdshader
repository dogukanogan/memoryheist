shader_type spatial;
uniform vec3 tint : source_color = vec3(0.1);
uniform float weave = 60.0;
uniform float bump = 0.12;
uniform float strands = 0.0;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	float w = sin(p.x * weave) * sin(p.y * weave) * sin(p.z * weave);
	float s = sin(p.x * 38.0 - p.y * 16.0 + sin(p.z * 6.0) * 2.0) * 0.5 + 0.5;
	ALBEDO = tint * (1.0 + bump * w) * mix(1.0, 0.62 + 0.76 * s, strands);
	ROUGHNESS = mix(0.88, 0.58, strands);
	SPECULAR = mix(0.25, 0.5, strands);
	RIM = 0.45;
	RIM_TINT = 0.75;
}
