// Shared by the Earth and Moon ground shaders: how the baked maps are laid along the flight path (see land.gd).
uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D aux_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 map_origin;
uniform vec2 map_size;
uniform float base_y = -11.0;

float path_x(float z) { return sin(-z * 0.0011) * 25.0; }

float fold_d(float d) {
	float last = map_origin.y + map_size.y - 40.0;
	if (d <= last) { return d; }
	float span = last - 5400.0;
	float t = mod(d - last, 2.0 * span);
	return t < span ? last - t : last - (2.0 * span - t);
}

vec2 map_uv(vec2 ud) { return (vec2(ud.x, fold_d(ud.y)) - map_origin) / map_size; }

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}
