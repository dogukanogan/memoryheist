shader_type spatial;
#include "fog.gdshaderinc"
uniform float wall_height = 2.3;
varying vec3 world;
varying vec3 face;
varying flat vec2 tile;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = NORMAL;
	tile = floor((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz / tile_size);
}

void fragment() {
	vec4 fog = texture(fog_map, (tile + 0.5) / map_size);
	float tone = hash(tile);
	float grain = noise(world.xz * 6.0 + world.y * 5.0);
	vec3 base = mix(vec3(0.085, 0.11, 0.16), vec3(0.12, 0.145, 0.20), tone) * (0.85 + 0.3 * grain);
	float glow = 0.0;
	if (face.y > 0.5) {
		vec2 local = abs(fract(world.xz / tile_size) - 0.5);
		float edge = max(local.x, local.y);
		base = mix(base * 0.62, base * 1.3, smoothstep(0.40, 0.43, edge));
		glow = smoothstep(0.455, 0.47, edge) * 0.30;
	} else {
		float along = abs(face.x) > 0.5 ? world.z : world.x;
		float h = world.y / wall_height;
		float slot = smoothstep(0.46, 0.49, abs(fract(along / tile_size * 2.0) - 0.5));
		base = mix(base, base * 0.35, slot);
		base = mix(base, base * 0.45, smoothstep(0.16, 0.14, h));
		glow = smoothstep(0.018, 0.008, abs(h - 0.80)) * (1.0 - slot);
	}
	vec3 trim = mix(vec3(0.10, 0.55, 0.62), vec3(1.0, 0.16, 0.10) * (0.75 + 0.5 * sin(TIME * 5.0)), alarm);
	ALBEDO = base * mix(0.03, 1.0, fog.a);
	EMISSION = trim * glow * (0.05 + 1.15 * fog.a) + fog.rgb * (glow * 2.0 + 0.06);
	ROUGHNESS = 0.48;
	METALLIC = 0.45;
	SPECULAR = 0.5 * fog.a;
}
