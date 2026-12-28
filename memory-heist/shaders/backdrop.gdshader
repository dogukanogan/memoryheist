shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform vec3 low : source_color = vec3(0.045, 0.02, 0.09);
uniform vec3 high : source_color = vec3(0.16, 0.10, 0.30);
uniform vec3 warm : source_color = vec3(1.0, 0.62, 0.42);
uniform float joy = 0.0;
varying vec3 p;
float hash(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { p = normalize(VERTEX); }
void fragment() {
	vec3 d = normalize(p);
	vec3 c = mix(low, high, smoothstep(-0.5, 0.35, d.y + 0.25 * sin(d.x * 3.0)));
	c = mix(c, warm * 0.75, joy * smoothstep(0.60, -0.45, abs(d.y - 0.02)) * 0.85);
	vec2 uv = vec2(atan(d.x, d.z) * 9.0, d.y * 14.0);
	for (int layer = 0; layer < 2; layer++) {
		vec2 q = uv * (1.0 + float(layer) * 0.8) + vec2(TIME * 0.05, -TIME * 0.09 * (1.0 + float(layer)));
		vec2 cell = floor(q);
		vec2 spot = vec2(hash(cell), hash(cell + 9.0)) * 0.6 + 0.2;
		float size = 0.06 + 0.16 * hash(cell + 3.0);
		float dot_ = smoothstep(size, size * 0.55, length(fract(q) - spot)) * step(0.62, hash(cell + 5.0));
		c += dot_ * mix(vec3(0.45, 0.35, 0.9), vec3(1.0, 0.6, 0.35), max(hash(cell + 1.0) * 0.6, joy)) * (0.08 + 0.10 * sin(TIME + hash(cell) * 6.0) + 0.10 * joy);
	}
	ALBEDO = c;
}
