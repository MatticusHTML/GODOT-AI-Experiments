shader_type spatial;
render_mode cull_back;
// Mission 2's Moon. The baked map (tools/level_overhaul/moon_land.py) gives the shape down to a few meters; this adds what is
// smaller: fist to house sized craters, pebbles and powder. Moon dust sends light back toward the sun instead of fading to
// the edges, so hills stay bright right up to a hard black shadow, as in the Apollo photos.
#include "res://scripts/land.gdshaderinc"

uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wpos;
varying vec2 ud;
varying float sun_vis;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 1.0)).xyz;
	ud = vec2(w.x - path_x(w.z), -w.z);
	w.y = base_y + textureLod(height_map, map_uv(ud), 0.0).r + VERTEX.y * 12.0;
	wpos = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

// Slope (x, z) and brightness of a layer of small bowl craters, one or none per cell.
vec3 pits(vec2 p, float size, float share) {
	vec2 g = p / size;
	vec2 id = floor(g);
	vec3 o = vec3(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = id + vec2(float(i), float(j));
			float r = hash21(c + 3.1);
			if (r > share) { continue; }
			vec2 at = c + 0.25 + 0.5 * vec2(hash21(c + 7.7), hash21(c + 15.3));
			float R = 0.14 + 0.36 * hash21(c + 23.9) * hash21(c + 31.0);
			vec2 v = g - at;
			float q = length(v) / R;
			if (q > 2.4) { continue; }
			vec2 dir = v / max(length(v), 1e-4);
			float soft = 0.35 + 0.65 * hash21(c + 41.0);
			float s = q < 1.0 ? 0.95 * q * smoothstep(1.0, 0.86, q) - 0.25 * smoothstep(0.86, 1.0, q) : -0.34 * exp(-(q - 1.0) * 3.4);
			o.xy += dir * s * soft;
			o.z += (q < 1.0 ? -0.05 : 0.10 * exp(-(q - 1.0) * 3.0)) * soft;
		}
	}
	return o;
}

void fragment() {
	vec2 p = wpos.xz;
	vec4 aux = texture(aux_map, map_uv(ud));
	vec3 n = vec3(aux.r * 2.0 - 1.0, 0.0, aux.g * 2.0 - 1.0);
	n.y = sqrt(max(0.05, 1.0 - n.x * n.x - n.z * n.z));
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float slope = 1.0 - n.y;
	vec3 a = pits(p, 11.0, 0.5) * (1.0 - smoothstep(300.0, 900.0, dist));
	vec3 b = pits(p + 5.0, 4.1, 0.6) * (1.0 - smoothstep(110.0, 340.0, dist));
	vec3 c = pits(p + 9.0, 1.45, 0.6) * (1.0 - smoothstep(35.0, 120.0, dist));
	vec2 g = (a.xy * 0.42 + b.xy * 0.40 + c.xy * 0.34) * (1.0 - smoothstep(0.12, 0.3, slope) * 0.8);
	// powder and pebbles
	float nearby = 1.0 - smoothstep(30.0, 200.0, dist);
	vec3 gn = texture(grain_n, p * 0.45).xyz * 2.0 - 1.0;
	vec3 gn2 = texture(grain_n, p * 0.11 + 0.3).xyz * 2.0 - 1.0;
	g -= gn.xy * 0.30 * nearby + gn2.xy * 0.22 * (1.0 - smoothstep(120.0, 600.0, dist));
	// bare rock where it is too steep for dust to lie
	float bare = smoothstep(0.16, 0.34, slope + (vnoise(p * 0.12) - 0.5) * 0.12);
	vec3 rn = texture(rock_n, wpos.xy * 0.09 + wpos.zz * 0.07).xyz * 2.0 - 1.0;
	g -= rn.xy * 0.8 * bare * (1.0 - smoothstep(200.0, 1200.0, dist));
	n = normalize(n - vec3(g.x, 0.0, g.y));
	float shade = aux.a;
	float tone = mix(0.06, 0.30, smoothstep(0.22, 0.90, shade));
	tone *= 0.88 + 0.24 * vnoise(p * 0.9) * (1.0 - smoothstep(80.0, 300.0, dist)) + 0.12 * vnoise(p * 0.06);
	tone *= 1.0 + a.z + b.z + c.z;
	vec3 col = tone * mix(vec3(1.0, 0.965, 0.91), vec3(0.93, 0.97, 1.0), vnoise(p * 0.0035));
	float rk = dot(texture(rock, wpos.xy * 0.07 + wpos.zz * 0.05).rgb, vec3(0.33));
	col = mix(col, col * (0.55 + 1.5 * rk), bare * 0.8);
	// sparkle of glass beads in the dust close by
	float bead = step(0.9975, hash21(floor(p * 26.0))) * (1.0 - smoothstep(8.0, 45.0, dist));
	ALBEDO = col + bead * 0.12;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	sun_vis = aux.b;
	AO = clamp(0.45 + shade * 0.8, 0.0, 1.0) * 0.6;
}

void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float nv = clamp(dot(NORMAL, VIEW), 0.02, 1.0);
	float shadow = ATTENUATION;
	float lunar = nl;
	if (LIGHT_IS_DIRECTIONAL) {
		shadow *= sun_vis;
		// Lommel-Seeliger: equally bright whichever way you look at it, plus the glow around the anti-sun point
		lunar = mix(nl, 1.55 * nl / (nl + nv + 0.08), 0.72);
		lunar *= 1.0 + 0.55 * exp(-acos(clamp(dot(LIGHT, VIEW), -1.0, 1.0)) * 5.0);
	}
	DIFFUSE_LIGHT += lunar * shadow * LIGHT_COLOR / PI;
}
