shader_type spatial;
render_mode cull_disabled;
// Byte's face screen: a little pixel face that blinks, looks around, gets happy now and then,
// and moves its mouth while Byte is talking on the radio (talk = 0..1).

uniform vec3 box_pos;
uniform vec3 box_size = vec3(1.0);
uniform float talk = 0.0;
uniform float seed = 0.0;
uniform float hurt = 0.0;          // 0 = fine, 1 = glitchy, 2 = worried, 3 = panicking on a cracked screen (ship_damage.gd)
uniform vec4 col : source_color = vec4(0.3, 1.0, 0.45, 1.0);

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

float rect(vec2 c, vec2 a, vec2 b) {
	return step(a.x, c.x) * step(c.x, b.x) * step(a.y, c.y) * step(c.y, b.y);
}

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void fragment() {
	vec2 uv = (lp.xy - box_pos.xy) / max(box_size.xy, vec2(0.001));
	uv.x = 1.0 - uv.x;                       // seen from the front
	float t = TIME + seed;
	// a glitchy row now and then
	float row_glitch = step(0.985 - 0.05 * hurt, hash(floor(t * 9.0))) * (hash(floor(uv.y * 14.0) + floor(t * 9.0)) - 0.5) * (0.12 + 0.06 * hurt);
	uv.x += row_glitch;
	vec2 g = vec2(20.0, 14.0);
	vec2 c = floor(uv * g);                  // pixel cell: x 0..19, y 0..13 (y up)
	vec2 f = fract(uv * g);
	float on = 0.0;
	// blink every ~3.3 s, look left/right in steps, happy eyes for a moment every ~11 s
	float blink = step(mod(t, 3.3), 0.13);
	float step_look = floor(mod(t * 0.45, 4.0));
	float lx = step_look == 1.0 ? -1.0 : (step_look == 3.0 ? 1.0 : 0.0);
	float happy = step(mod(t, 11.0), 1.6) * step(hurt, 0.5);
	float knocked = step(2.5, hurt) * step(mod(t, 5.0), 1.7);          // X X eyes for a moment
	for (int e = 0; e < 2; e++) {
		float ex = (e == 0 ? 5.0 : 12.0) + lx;
		float side = e == 0 ? 1.0 : -1.0;       // +1 = the inner corner is to the right
		if (knocked > 0.5) {
			float cx = c.x - ex - 1.0;
			float cy = c.y - 8.0;
			on += step(abs(abs(cx) - abs(cy)), 0.1) * step(abs(cx), 2.1);
		} else if (hurt > 1.5) {
			// round worried eyes under slanted brows (high in the middle of the face)
			on += rect(c, vec2(ex, 6.0), vec2(ex + 2.0, 9.0)) * (1.0 - blink) - rect(c, vec2(ex + 1.0, 7.0), vec2(ex + 1.0, 8.0)) * (1.0 - blink);
			on += rect(c, vec2(ex, 6.0), vec2(ex + 2.0, 6.0)) * blink;
			on += rect(c, vec2(ex + 1.0 + side, 12.0), vec2(ex + 1.0 + side, 12.0)) + rect(c, vec2(ex + 1.0, 12.0), vec2(ex + 1.0, 12.0))
				+ rect(c, vec2(ex + 1.0 - side, 11.0), vec2(ex + 1.0 - side, 11.0));
		} else if (happy > 0.5) {
			// ^ ^ eyes
			on += rect(c, vec2(ex, 8.0), vec2(ex, 8.0)) + rect(c, vec2(ex + 1.0, 9.0), vec2(ex + 1.0, 9.0))
				+ rect(c, vec2(ex + 2.0, 8.0), vec2(ex + 2.0, 8.0));
		} else if (blink > 0.5) {
			on += rect(c, vec2(ex, 8.0), vec2(ex + 2.0, 8.0));
		} else {
			on += rect(c, vec2(ex, 7.0), vec2(ex + 2.0, 10.0));
			// a dark pupil highlight corner
			on -= rect(c, vec2(ex + 2.0, 10.0), vec2(ex + 2.0, 10.0)) * 0.6;
		}
	}
	// mouth: a smile, or an open mouth that flaps while talking
	float open_m = talk * (0.5 + 0.5 * sin(t * 19.0)) * (0.6 + 0.4 * sin(t * 7.3));
	if (open_m > 0.15) {
		float h = floor(1.0 + open_m * 3.0);
		on += rect(c, vec2(7.0, 3.0), vec2(12.0, 3.0 + h)) - rect(c, vec2(8.0, 4.0), vec2(11.0, 2.0 + h)) * step(2.0, h);
	} else if (hurt > 1.5) {
		// a wobbly mouth
		on += rect(c, vec2(6.0, 2.0), vec2(13.0, 4.0)) * step(abs(c.y - 3.0 - step(1.0, mod(c.x + floor(t * 3.0), 4.0) - 1.0)), 0.1);
	} else {
		on += rect(c, vec2(7.0, 3.0), vec2(12.0, 3.0)) + rect(c, vec2(6.0, 4.0), vec2(6.0, 4.0))
			+ rect(c, vec2(13.0, 4.0), vec2(13.0, 4.0));
	}
	on = clamp(on, 0.0, 1.0);
	// dead pixels, then bursts of static
	on *= step(0.014 * hurt, hash(c.x * 3.7 + c.y * 41.3 + 0.5));
	float snow = step(2.5, hurt) * step(0.72, hash(floor(t * 2.3) + 4.0));
	on = mix(on, step(0.55, hash(c.x * 1.3 + c.y * 17.0 + floor(t * 24.0))), snow * 0.7);
	float gap = step(0.1, f.x) * step(0.1, f.y);
	float scan = 0.78 + 0.22 * step(0.5, fract(uv.y * 64.0 - t * 2.0));
	float flicker = 0.94 + 0.06 * hash(floor(t * 30.0));
	vec3 bg = vec3(0.012, 0.022, 0.016);
	float lit = on * gap * scan * flicker;
	// a crack across the glass
	if (hurt > 1.5) {
		vec2 q = uv - vec2(0.88, 0.84);
		float a = atan(q.y, q.x) * 1.4324;       // 9 spokes
		float id = floor(a);
		float r = length(q);
		float ln = abs(fract(a) - 0.5 - (hash(id + 2.0) - 0.5) * 0.6 - 0.08 * sin(r * 40.0 + id)) * r * 0.7;
		float crack = smoothstep(0.009, 0.003, ln) * step(r, (0.08 + 0.13 * hurt) * (0.6 + 0.6 * hash(id + 9.0)));
		lit *= 1.0 - crack * 0.6;
		bg = mix(bg, vec3(0.5, 0.6, 0.55), crack * 0.6);
	}
	ALBEDO = bg;
	ROUGHNESS = 0.15;
	SPECULAR = 0.6;
	EMISSION = col.rgb * (lit * 5.0 + 0.015 * scan);   // bright enough to bloom, like a real screen
}
