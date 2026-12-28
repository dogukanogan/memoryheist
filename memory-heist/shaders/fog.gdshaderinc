// fog_map holds one texel per tile: rgb = scan light, a = how well the player sees it.
uniform sampler2D fog_map : filter_nearest, repeat_disable;
uniform sampler2D fog_soft : filter_linear, repeat_disable;
uniform vec2 map_size = vec2(25.0, 17.0);
uniform float tile_size = 3.0;
uniform float alarm = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
