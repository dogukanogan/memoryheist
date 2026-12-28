shader_type spatial;
#include "fog.gdshaderinc"
// Walls are the folds of the mind: soft ridges with signals running along them.
uniform float wall_height = 2.3;
varying vec3 world;
varying flat vec2 tile;

float folds(vec2 q) {
	float a = noise(q * 0.55) * 6.0;
	float bend = noise(q * 0.9 + 7.0) * 5.0;
	return abs(sin(q.x * 1.5 + a) + sin(q.y * 1.5 + bend)) * 0.5;
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tile = floor((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz / tile_size);
	float up = clamp(NORMAL.y, 0.0, 1.0);
	float ridge = smoothstep(0.0, 0.5, folds(w.xz));
	w.y += up * (ridge * 0.34 - 0.20);
	world = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	vec4 fog = texture(fog_map, (tile + 0.5) / map_size);
	vec3 face = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float top = smoothstep(0.45, 0.85, face.y);
	float fold = folds(world.xz);
	float groove = smoothstep(0.26, 0.02, fold);
	float grain = noise(world.xz * 7.0 + world.y * 5.0);
	vec3 base = mix(vec3(0.30, 0.13, 0.27), vec3(0.42, 0.20, 0.33), smoothstep(0.0, 0.9, fold)) * (0.85 + 0.3 * grain);
	base = mix(vec3(0.17, 0.09, 0.22) * (0.7 + 0.6 * world.y / wall_height), base, top);
	base = mix(base, base * 0.30, groove * top);

	// Thin nerves in the grooves, with pulses travelling through them.
	float nerve = smoothstep(0.07, 0.0, fold) * top;
	float pulse = pow(0.5 + 0.5 * sin(world.x * 0.7 + world.z * 0.5 + noise(world.xz * 0.4) * 9.0 - TIME * 2.4), 8.0);
	float skirt = smoothstep(0.16, 0.0, world.y) * (1.0 - top);
	vec3 calm = mix(vec3(0.20, 0.55, 1.0), vec3(1.0, 0.45, 0.75), noise(world.xz * 0.12));
	vec3 trim = mix(calm, vec3(1.0, 0.18, 0.16), alarm * 0.8);
	ALBEDO = base * mix(0.03, 1.0, fog.a);
	EMISSION = trim * (nerve * (0.10 + 1.7 * pulse) + skirt * 0.30) * (0.06 + 1.1 * fog.a) + fog.rgb * (nerve * 0.8 + skirt * 1.3 + 0.05);
	ROUGHNESS = 0.55;
	SPECULAR = 0.45 * fog.a;
	RIM = 0.3 * fog.a;
	RIM_TINT = 0.8;
}
