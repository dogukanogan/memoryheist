shader_type spatial;
uniform vec2 look = vec2(0.0);
uniform vec3 iris : source_color = vec3(0.34, 0.15, 0.05);
uniform float glow = 0.0;
varying vec3 p;
void vertex() { p = normalize(VERTEX); }
void fragment() {
	vec2 q = p.xy - look;
	float d = p.z > 0.0 ? length(q) : 2.0;
	float a = atan(q.y, q.x);
	float fiber = 0.75 + 0.25 * sin(a * 34.0 + sin(a * 9.0) * 2.0);
	vec3 white = vec3(0.93, 0.93, 0.95) * (1.0 - 0.28 * smoothstep(0.30, 0.85, p.y));
	vec3 ring = mix(iris * 2.4, iris * 0.8, smoothstep(0.16, 0.46, d)) * fiber;
	ring += iris * 2.2 * smoothstep(0.1, -0.35, q.y) * smoothstep(0.46, 0.30, d);
	vec3 c = mix(ring, white, smoothstep(0.455, 0.49, d));
	c = mix(c, vec3(0.05, 0.02, 0.02), smoothstep(0.05, 0.0, abs(d - 0.465)) * 0.8);
	c = mix(vec3(0.008), c, smoothstep(0.215, 0.245, d));
	float shine = smoothstep(0.115, 0.085, length(q - vec2(0.17, 0.20))) + 0.55 * smoothstep(0.06, 0.04, length(q - vec2(-0.16, -0.19)));
	ALBEDO = c;
	EMISSION = vec3(shine) * 0.95 * step(0.0, p.z) + vec3(0.55, 0.45, 1.0) * glow * smoothstep(0.46, 0.0, d) * 3.0;
	ROUGHNESS = 0.06;
	SPECULAR = 0.6;
}
