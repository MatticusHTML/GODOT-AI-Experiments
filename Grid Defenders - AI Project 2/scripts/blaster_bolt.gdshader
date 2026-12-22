shader_type spatial;
// One blaster shot in flight: a white-hot core inside a colored glow, with a tail that thins out and fades.
// The shot's node sits at the tip and the tail trails back along +Z. See shot_fx.gd for each pilot's settings.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://scripts/blaster_common.gdshaderinc"

uniform int kind = 0;                      // 0 = clean beam (Redline), 1 = glitchy pixels (Byte), 2 = bubbly plasma (Zuzu), 3 = a pulse with rings (Typo)
uniform vec3 core_color : source_color = vec3(1.0);
uniform vec3 glow_color : source_color = vec3(1.0, 0.2, 0.2);
uniform vec3 rim_color : source_color = vec3(1.0);
uniform float energy = 3.0;                // how far past white it goes (this is what makes it bloom)
uniform float radius = 0.3;                // of the glow
uniform float core = 0.25;                 // how much of the radius is white-hot
uniform float len = 3.0;                   // of the tail
uniform float taper = 0.4;                 // tail width compared to the tip
uniform float fade = 1.5;                  // how fast the tail dies out
uniform float cover = 0.6;                 // how much the glow hides what is behind it (keeps shots visible on a bright sky)
uniform float min_px = 2.0;
instance uniform float seed = 0.0;
instance uniform float grown = 1.0;        // how much of the tail is out of the gun yet

varying vec2 v_uv;
varying flat vec3 v_dim;
varying flat float v_near;                 // above 1 when the shot flies toward the camera: how much farther away its tail is
varying flat vec2 v_dir;                   // the way the shot points on screen

void vertex() {
	float sc = length(MODELVIEW_MATRIX[2].xyz);
	vec3 head = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 tail = (MODELVIEW_MATRIX * vec4(0.0, 0.0, len * grown, 1.0)).xyz;
	vec3 pos;
	vec2 uv;
	vec3 dim;
	float r = radius * sc;
	float thin = taper;
	float px_floor = min_px;
	vec2 corner = VERTEX.xy;
	streak_card(head, tail, r, thin, px_floor, corner, 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), pos, uv, dim);
	VERTEX = pos;
	v_uv = uv;
	v_dim = dim;
	v_near = max(1.0, max(-tail.z, 0.4) / max(-head.z, 0.4));
	vec2 dir = head.xy / -head.z - tail.xy / max(-tail.z, 0.4);
	v_dir = length(dir) > 0.0001 ? normalize(dir) : vec2(0.0, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(pos, 1.0);
}

// how far a point is from the streak: 0 on its center line, 1 at the edge of the glow
float streak_dist(vec2 p, bool square) {
	float a = clamp(p.y / max(v_dim.z, 0.0001), 0.0, 1.0);
	float r = mix(v_dim.y, v_dim.x, a);
	vec2 q = vec2(p.x, p.y - clamp(p.y, 0.0, v_dim.z));
	return (square ? max(abs(q.x), abs(q.y)) : length(q)) / r;
}

void fragment() {
	vec2 p = v_uv;
	float rh = v_dim.x;
	float along = clamp(p.y / max(v_dim.z, 0.0001), 0.0, 1.0);
	along = along * v_near / (1.0 + along * (v_near - 1.0));
	// seen end-on there is no tail to fade
	float tail_fade = mix(1.0, pow(along, fade), clamp(v_dim.z / rh * 0.5, 0.0, 1.0));
	vec3 col = vec3(0.0);
	float alpha = 0.0;
	if (kind == 1) {
		// chunky cells that drop out and jump, with the red and blue pictures slipping apart like a bad signal
		float cell = rh / 2.5;
		vec2 id = floor(p / cell);
		float tick = floor(TIME * 24.0);
		float row = hash2(vec2(id.y, tick + seed * 31.0));
		float slip = (row > 0.72 ? (row - 0.86) * 6.0 : 0.0) * cell * (1.0 - along * 0.7);
		vec2 c = (id + 0.5) * cell;
		c.x += slip;
		float gone = step(mix(0.62, 0.02, along), hash2(id + vec2(tick * 3.7, seed * 17.0)));
		float dg = streak_dist(c, true);
		float dr = streak_dist(c + vec2(cell, 0.0), true);
		float db = streak_dist(c - vec2(cell, 0.0), true);
		float body = step(dg, 0.62) * gone;
		float hot = step(dg, 0.25) * gone;
		float ghost_r = step(dr, 0.62) * (1.0 - body) * gone;
		float ghost_b = step(db, 0.62) * (1.0 - body) * gone;
		float halo = pow(max(0.0, 1.0 - streak_dist(p, false)), 2.0);
		col = glow_color * body * energy + core_color * hot * energy * 1.5;
		col += (vec3(1.0, 0.1, 0.45) * ghost_r + vec3(0.1, 0.85, 1.0) * ghost_b) * energy * 0.45;
		col += glow_color * halo * energy * 0.25;
		alpha = clamp(body + (ghost_r + ghost_b) * 0.5 + halo * cover * 0.4, 0.0, 1.0);
	} else {
		float d = streak_dist(p, false);
		if (kind == 2) {
			// the edge of the plasma boils
			float ang = atan(p.x, p.y - v_dim.z);
			d += (sin(ang * 3.0 + TIME * 19.0 + seed * 20.0) + sin(ang * 5.0 - TIME * 27.0 + seed * 9.0)) * 0.05 * smoothstep(0.1, 0.6, d);
		}
		float halo = pow(max(0.0, 1.0 - d), 1.7);
		float body = smoothstep(core * 1.7, core * 0.7, d);
		col = glow_color * halo * energy + core_color * body * energy * 1.3;
		alpha = clamp(body + halo * cover, 0.0, 1.0);
	}
	col *= tail_fade;
	alpha *= tail_fade;
	if (kind == 2) {
		// a thin soap film around the hot middle, with a glint, and little bubbles that peel off behind
		vec2 q = vec2(p.x, p.y - v_dim.z) / rh;
		float film_d = abs(length(q) - 0.74);
		float aa = fwidth(q.x) + 0.02;
		float film = smoothstep(0.035 + aa, 0.0, film_d);
		vec2 lit = vec2(dot(vec2(-0.4, 0.4), vec2(-v_dir.y, v_dir.x)), dot(vec2(-0.4, 0.4), v_dir));   // always upper left on screen
		float glint = smoothstep(0.1 + aa, 0.03, length(q - lit));
		col += rim_color * film * energy * 0.3 + vec3(glint * energy);
		alpha = max(alpha, max(film * 0.4, glint));
		for (int i = 0; i < 4; i++) {
			float fi = float(i);
			float go = fract(hash1(fi + seed * 13.0) + TIME * 1.7);
			vec2 at = vec2(sin(fi * 2.4 + go * 5.0 + seed * 6.0) * 0.55 * rh, v_dim.z * (1.0 - go));
			float br = rh * mix(0.2, 0.09, go);
			float bd = length(p - at) / br;
			float b = (smoothstep(0.35, 0.0, abs(bd - 0.8)) + smoothstep(0.4, 0.0, bd) * 0.4) * (1.0 - go) * step(rh, v_dim.z);
			col += mix(rim_color, glow_color, hash1(fi + 3.0)) * b * energy * 0.7;
			alpha = max(alpha, b * 0.7);
		}
	}
	if (kind == 3) {
		// a calm ring around the tip, and smaller ones that slide back along the tail, like a tape running backward
		vec2 q = vec2(p.x, p.y - v_dim.z) / rh;
		float aa = fwidth(q.x) + 0.02;
		float ring = smoothstep(0.07 + aa, 0.0, abs(length(q) - 0.72));
		col += mix(glow_color, rim_color, 0.55) * ring * energy * 0.8;
		alpha = max(alpha, ring * 0.85);
		for (int i = 0; i < 3; i++) {
			float go = fract(float(i) / 3.0 + TIME * 2.6 + seed);
			vec2 c = vec2(p.x, (p.y - v_dim.z * (1.0 - go)) * 1.7) / (rh * mix(0.62, 0.3, go));
			float b = smoothstep(0.24 + aa, 0.0, abs(length(c) - 0.8)) * (1.0 - go) * step(rh, v_dim.z);
			col += glow_color * b * energy;
			alpha = max(alpha, b * 0.6);
		}
	}
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
