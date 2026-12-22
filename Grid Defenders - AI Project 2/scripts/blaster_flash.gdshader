shader_type spatial;
// The two quick lights of a blaster: the flash at the muzzle and the flash with a shockwave where the shot lands.
// A single card that faces the camera. `age` runs from 0 (just went off) to 1 (gone).
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://scripts/blaster_common.gdshaderinc"

uniform int kind = 0;                      // 0 = sharp flare (Redline), 1 = pixels (Byte), 2 = bubbly ring (Zuzu), 3 = a ring that closes instead of opening (Typo)
uniform bool hit = false;                  // false = at the muzzle, true = where it lands (adds the shockwave)
uniform vec3 core_color : source_color = vec3(1.0);
uniform vec3 glow_color : source_color = vec3(1.0, 0.2, 0.2);
uniform vec3 rim_color : source_color = vec3(1.0);
uniform float energy = 4.0;
uniform float radius = 0.7;
uniform float pull = 0.3;                  // how far it is drawn in front of what it sits on
instance uniform float age = 0.0;
instance uniform float seed = 0.0;

varying vec2 v_p;

void vertex() {
	vec3 c = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	c += normalize(-c) * pull;
	float r = radius * length(MODELVIEW_MATRIX[0].xyz);
	vec2 corner = vec2(VERTEX.x, VERTEX.y * 2.0 - 1.0);
	c.xy += corner * r;
	v_p = corner;
	POSITION = PROJECTION_MATRIX * vec4(c, 1.0);
}

void fragment() {
	vec2 p = v_p;
	float left = 1.0 - age;
	if (kind == 1) {
		p = (floor(p * 7.0) + 0.5) / 7.0;
	}
	float d = kind == 1 ? max(abs(p.x), abs(p.y)) : length(p);
	float ang = atan(p.y, p.x);
	// uneven spikes, different every shot
	float spikes = 0.0;
	if (kind == 0) {
		// a long thin glint sideways and a short one up, like light catching a lens
		spikes = smoothstep(0.05, 0.0, abs(p.y)) * pow(max(0.0, 1.0 - abs(p.x)), 1.5);
		spikes += smoothstep(0.04, 0.0, abs(p.x)) * pow(max(0.0, 1.0 - abs(p.y) * 1.8), 1.5) * 0.7;
	} else if (kind == 1) {
		spikes = step(min(abs(p.x), abs(p.y)), 0.1) * step(d, 0.9) * step(0.35, hash2(floor(v_p * 7.0) + seed * 40.0 + floor(age * 4.0)));
	} else if (kind == 3) {
		// everything runs backward: the ring shrinks in
		spikes = smoothstep(0.09, 0.0, abs(d - mix(0.85, 0.15, age))) * 0.9;
	} else {
		float k = 0.5 + 0.5 * sin(ang * 5.0 + seed * 40.0) * sin(ang * 3.0 - seed * 17.0);
		spikes = pow(max(0.0, 1.0 - d / (0.35 + 0.5 * k)), 2.0);
	}
	float ball = pow(max(0.0, 1.0 - length(v_p) * (hit ? 1.7 : 1.5)), 2.2);
	float hot = smoothstep(0.3, 0.08, d);
	vec3 col = glow_color * (ball + spikes) * energy + core_color * hot * energy;
	float alpha = clamp(hot + ball * 0.6 + spikes * 0.7, 0.0, 1.0);
	float quick = left * left;
	col *= quick;
	alpha *= quick;
	if (hit) {
		// the shockwave: a hairline ring that races out and thins away
		float open = 1.0 - pow(1.0 - age, 2.5);
		float rr = kind == 3 ? mix(0.9, 0.05, open) : mix(0.12, 0.9, open);
		float w = mix(0.1, 0.025, open);
		float ring = smoothstep(w, 0.0, abs((kind == 1 ? max(abs(v_p.x), abs(v_p.y)) : length(v_p)) - rr)) * left;
		if (kind == 1) {
			ring *= step(0.45, hash2(floor(v_p * 9.0) + seed * 11.0));
		}
		col += rim_color * ring * energy * 0.5;
		alpha = max(alpha, ring * 0.6);
	}
	// never show the edge of the card
	float edge = smoothstep(1.0, 0.9, max(abs(v_p.x), abs(v_p.y)));
	ALBEDO = col * edge;
	ALPHA = alpha * edge;
}
