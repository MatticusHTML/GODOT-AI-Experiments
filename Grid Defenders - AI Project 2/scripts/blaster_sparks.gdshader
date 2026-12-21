shader_type spatial;
// Everything that flies off when a shot lands, in one mesh and one draw call (no particle system, so it stays quick on
// laptops). Every card in the mesh is one spark; where it is comes only from `age`, the seconds since the hit.
// The burst sprays out around the node's +Z, back the way the shot came from.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://scripts/blaster_common.gdshaderinc"

uniform int kind = 0;                      // 0 = hot streaks (Redline), 1 = square pixels (Byte), 2 = droplets and bubbles (Zuzu)
uniform vec3 hot_color : source_color = vec3(1.0);
uniform vec3 cool_color : source_color = vec3(1.0, 0.3, 0.1);
uniform vec3 alt_color : source_color = vec3(1.0);
uniform float energy = 3.0;
uniform float speed = 14.0;
uniform float drag = 4.0;
uniform float fall = 9.0;                  // pull toward the ground (below 0 = floats up)
uniform float life = 0.35;
uniform float size = 0.05;
uniform float stretch = 0.03;              // streak length, in seconds of flight
uniform float cone = 0.8;                  // 0 = a tight jet, 1 = half a ball, 2 = every direction
instance uniform float age = 0.0;
instance uniform float seed = 0.0;

varying vec2 v_uv;
varying flat vec3 v_dim;
varying flat vec4 v_info;                  // how far through its life, brightness, color pick, bubble or drop

vec3 spot(vec3 dir, float v, float t) {
	return dir * v * (1.0 - exp(-drag * t)) / drag;
}

void vertex() {
	float id = UV2.x;
	float a = hash1(id + seed * 57.0) * TAU;
	float up = hash1(id * 1.7 + seed * 91.0);
	float z = 1.0 - up * cone;
	float s = sqrt(max(0.0, 1.0 - z * z));
	vec3 dir = vec3(cos(a) * s, sin(a) * s, z);
	float rnd = hash1(id * 2.3 + seed * 13.0);
	float v = speed * mix(0.25, 1.0, rnd * rnd);
	float my_life = life * mix(0.45, 1.0, hash1(id * 3.1 + seed * 7.0));
	float f = age / my_life;
	float is_bubble = kind == 2 && mod(id, 3.0) < 1.0 ? 1.0 : 0.0;
	float back = max(0.0, age - stretch);
	vec3 h = spot(dir, v, age);
	vec3 t = spot(dir, v, back);
	vec3 g = (VIEW_MATRIX * vec4(0.0, -1.0, 0.0, 0.0)).xyz * fall * (is_bubble > 0.5 ? -0.6 : 1.0);
	vec3 head = (MODELVIEW_MATRIX * vec4(h, 1.0)).xyz + g * age * age * 0.5;
	vec3 tail = (MODELVIEW_MATRIX * vec4(t, 1.0)).xyz + g * back * back * 0.5;
	if (kind == 1 || is_bubble > 0.5) {
		tail = head;
	}
	float r = size * mix(0.6, 1.3, hash1(id * 5.3)) * length(MODELVIEW_MATRIX[0].xyz);
	if (is_bubble > 0.5) {
		r *= 2.4;
	}
	r *= f < 1.0 ? mix(1.0, 0.45, f) : 0.0;
	vec3 pos;
	vec2 uv;
	vec3 dim;
	streak_card(head, tail, r, 0.4, f < 1.0 ? 1.0 : 0.0, VERTEX.xy, 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), pos, uv, dim);
	v_uv = uv;
	v_dim = dim;
	v_info = vec4(f, 1.0 - f * f, hash1(id * 7.7 + seed), is_bubble);
	POSITION = f < 1.0 ? PROJECTION_MATRIX * vec4(pos, 1.0) : vec4(0.0, 0.0, -10.0, 1.0);
}

void fragment() {
	float a = clamp(v_uv.y / max(v_dim.z, 0.0001), 0.0, 1.0);
	float r = mix(v_dim.y, v_dim.x, a);
	vec2 q = vec2(v_uv.x, v_uv.y - clamp(v_uv.y, 0.0, v_dim.z)) / max(r, 0.0001);
	vec3 tint = mix(hot_color, v_info.z > 0.7 ? alt_color : cool_color, clamp(v_info.x * 1.6 + 0.15, 0.0, 1.0));
	float m;
	if (kind == 1) {
		// square pixels blink out instead of fading
		m = step(max(abs(q.x), abs(q.y)), 0.72) * step(0.25, fract(v_info.x * 5.0 + v_info.z));
	} else if (v_info.w > 0.5) {
		float d = length(q);
		m = smoothstep(0.2, 0.04, abs(d - 0.75)) * 0.8 + smoothstep(0.24, 0.05, length(q - vec2(-0.3, 0.3)));
		tint = alt_color;
	} else {
		m = pow(max(0.0, 1.0 - length(q)), 0.7) * mix(0.35, 1.0, a);
	}
	m *= v_info.y;
	ALBEDO = tint * m * energy;
	ALPHA = clamp(m, 0.0, 1.0);
}
