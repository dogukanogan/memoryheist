shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// The way in: nerve fibres streaming past, seen from inside a tube.
uniform float travel = 0.0;
varying vec3 p;
float hash(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 q) {
	vec2 i = floor(q), f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { p = VERTEX; }
void fragment() {
	float turn = atan(p.z, p.x);
	float along = p.y * 0.16;
	vec2 ring = vec2(cos(turn), sin(turn)) * 1.6;
	float bend = noise(ring + along) * 5.0;
	float a = abs(sin(turn * 5.0 + bend + along * 2.0));
	float b = abs(sin(turn * 3.0 - bend * 1.3 - along * 3.0));
	float fibre = smoothstep(0.16, 0.0, a) + smoothstep(0.10, 0.0, b);
	float node = pow(noise(vec2(turn * 3.0, 0.0) + along * 6.0), 6.0) * 2.5;
	float pulse = pow(0.5 + 0.5 * sin(along * 14.0 + bend * 2.0 - TIME * 9.0), 10.0);
	vec3 hue = mix(vec3(0.20, 0.45, 1.0), vec3(1.0, 0.32, 0.62), noise(ring * 0.8 + along * 1.5));
	vec3 c = vec3(0.05, 0.015, 0.07) + hue * fibre * (0.35 + 2.6 * pulse) + vec3(1.0, 0.7, 0.45) * node * fibre * 2.0;
	float depth = length((VIEW_MATRIX * MODEL_MATRIX * vec4(p, 1.0)).xyz);
	c = mix(c, vec3(1.0, 0.90, 0.78) * 2.2, smoothstep(45.0, 140.0, depth) * travel);
	ALBEDO = c * mix(1.0, exp(-depth * 0.03), 1.0 - travel);
}
