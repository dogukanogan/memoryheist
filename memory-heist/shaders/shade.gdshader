shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint : source_color = vec3(0.7, 0.36, 1.0);
uniform float gone = 0.0;
varying vec3 p;
float hash(vec3 q) { return fract(sin(dot(q, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 q) {
	vec3 i = floor(q), f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	p = VERTEX;
	float loose = smoothstep(1.3, 0.1, VERTEX.y);
	VERTEX.x += sin(TIME * 3.1 + VERTEX.y * 5.0) * 0.10 * loose;
	VERTEX.z += cos(TIME * 2.6 + VERTEX.y * 4.0) * 0.10 * loose - loose * 0.10;
	VERTEX += NORMAL * gone * 0.35;
}
void fragment() {
	float n = noise(p * 5.0 - vec3(0.0, TIME * 1.3, 0.0));
	float edge = n - gone * 1.15;
	if (edge < 0.0) discard;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	float smoke = smoothstep(0.55, 0.85, n) * smoothstep(1.3, 0.3, p.y);
	ALBEDO = vec3(0.018, 0.012, 0.035) + tint * 0.02;
	EMISSION = tint * (rim * 0.75 + smoke * 0.35) + tint * 4.0 * smoothstep(0.10, 0.0, edge) * step(0.001, gone);
	ROUGHNESS = 0.75;
	SPECULAR = 0.2;
}
