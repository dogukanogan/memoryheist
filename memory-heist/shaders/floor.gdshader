shader_type spatial;
#include "fog.gdshaderinc"
uniform sampler2D tile_map : filter_nearest, repeat_disable;
varying vec3 world;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 grid = world.xz / tile_size;
	vec2 uv = grid / map_size;
	vec2 local = fract(grid) - 0.5;
	float kind = floor(texture(tile_map, uv).r * 10.0 + 0.5);
	vec4 fog = texture(fog_map, uv);
	float sight = mix(texture(fog_soft, uv).a, fog.a, 0.45);

	// Smooth dark glass with threads of thought drifting under it.
	float grain = noise(world.xz * 9.0) * 0.5 + noise(world.xz * 31.0) * 0.5;
	float drift = noise(world.xz * 0.5 + TIME * 0.05) * 5.0;
	float thread = abs(sin(world.x * 0.9 + drift) + sin(world.z * 0.9 - drift * 0.8));
	vec3 base = mix(vec3(0.13, 0.12, 0.23), vec3(0.20, 0.16, 0.30), noise(world.xz * 0.6)) * (0.88 + 0.24 * grain);
	float rough = mix(0.22, 0.42, grain);
	float metal = 0.15;
	vec3 lift = vec3(0.10, 0.12, 0.30) * smoothstep(0.10, 0.0, thread) * (0.6 + 0.4 * sin(TIME + world.x));

	if (kind == 3.0) { // water
		float t = TIME * 0.7;
		float w = noise(world.xz * 1.4 + vec2(t, t * 0.6)) + noise(world.xz * 2.7 - vec2(t * 0.8, t));
		base = mix(vec3(0.01, 0.07, 0.12), vec3(0.04, 0.24, 0.33), w * 0.5);
		float crest = smoothstep(0.06, 0.0, abs(w - 1.05));
		base += vec3(0.25, 0.55, 0.6) * crest * 0.5;
		lift = vec3(0.0, 0.07, 0.10) * (0.4 + crest);
		rough = 0.06; metal = 0.1;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(dFdx(w), 0.0, dFdy(w), 0.0)).xyz * 0.9);
	} else if (kind == 2.0) { // mud
		float m = noise(world.xz * 2.3) * 0.6 + noise(world.xz * 7.0) * 0.4;
		base = mix(vec3(0.13, 0.075, 0.04), vec3(0.30, 0.18, 0.10), m);
		rough = mix(0.25, 0.9, m); metal = 0.0;
	} else if (kind == 1.0) { // grass
		float g = noise(world.xz * 12.0) * 0.5 + noise(world.xz * 3.0) * 0.5;
		base = mix(vec3(0.03, 0.13, 0.07), vec3(0.12, 0.34, 0.16), g);
		rough = 0.95; metal = 0.0;
	}

	float edge = max(abs(local.x), abs(local.y));
	float ring = smoothstep(0.38, 0.45, edge) * (1.0 - smoothstep(0.455, 0.475, edge));
	float inner = 1.0 - smoothstep(0.40, 0.46, edge);
	float weave = 0.75 + 0.25 * sin((world.x + world.z) * 14.0 - TIME * 5.0);

	// Scanned tiles drop their own colour so the scan reads clearly.
	float lit = clamp(max(fog.r, max(fog.g, fog.b)), 0.0, 1.0);
	ALBEDO = base * mix(0.03, 1.0, sight) * (1.0 - 0.72 * lit);
	EMISSION = fog.rgb * (ring * 1.25 + inner * 0.30 * weave) + lift * sight
		+ vec3(0.05, 0.035, 0.09) * ring * (0.25 + sight * 0.5);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.5 * sight;
}
