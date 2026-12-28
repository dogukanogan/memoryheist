shader_type spatial;
// Face details are drawn from the head's own coordinates: blush, mouth and lips.
uniform vec3 tone : source_color = vec3(0.93, 0.66, 0.50);
uniform float smile = 1.0;
uniform float open_mouth = 0.0;
varying vec3 p;
void vertex() { p = VERTEX; }
float blob(vec2 a, vec2 c, vec2 r) { vec2 q = (a - c) / r; return exp(-dot(q, q)); }
void fragment() {
	vec2 m = vec2(abs(p.x), p.y);
	float front = smoothstep(0.1, 0.5, p.z);
	vec3 c = tone;
	float blush = blob(m, vec2(0.50, -0.27), vec2(0.21, 0.15)) * 0.55 + blob(m, vec2(0.0, -0.17), vec2(0.13, 0.10)) * 0.5
		+ blob(m, vec2(0.95, -0.05), vec2(0.12, 0.2)) * 0.35;
	c = mix(c, vec3(0.90, 0.24, 0.17), blush * (0.55 + 0.45 * step(0.0, p.z)));
	c *= 1.0 - 0.10 * blob(vec2(m.x, p.y), vec2(0.0, -0.30), vec2(0.12, 0.05)) * front;
	// Mouth: a curve that bends with the mood.
	float x = clamp(m.x / 0.27, 0.0, 1.0);
	float curve = -0.485 + smile * 0.085 * x * x;
	float thick = (0.013 + open_mouth * 0.05 * (1.0 - x * x)) * (1.0 - 0.55 * x);
	float inside = (1.0 - smoothstep(thick, thick + 0.012, abs(p.y - curve + open_mouth * 0.03))) * (1.0 - smoothstep(0.255, 0.285, m.x)) * front;
	float corner = blob(m, vec2(0.29, -0.485 + smile * 0.10), vec2(0.035, 0.045)) * front;
	float lip = blob(vec2(m.x, p.y), vec2(0.0, curve - 0.055), vec2(0.17, 0.030)) * front;
	c = mix(c, vec3(0.80, 0.30, 0.25), lip * 0.42);
	c = mix(c, c * 0.62, corner * 0.6);
	c = mix(c, vec3(0.24, 0.05, 0.05), inside * 0.92);
	ALBEDO = c;
	ROUGHNESS = 0.46;
	SPECULAR = 0.42;
	SSS_STRENGTH = 0.28;
	RIM = 0.25;
	RIM_TINT = 0.6;
}
