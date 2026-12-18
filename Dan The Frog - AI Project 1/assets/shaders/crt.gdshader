shader_type canvas_item;
// Full-screen retro filter: optional chunky pixels, scanlines and a soft vignette.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform bool crt_on = true;
uniform bool pixelate_on = false;

void fragment() {
	vec2 uv = SCREEN_UV;
	if (pixelate_on) {
		vec2 grid = (1.0 / SCREEN_PIXEL_SIZE) / 3.0;
		uv = (floor(uv * grid) + 0.5) / grid;
	}
	vec3 col = texture(screen_tex, uv).rgb;
	if (crt_on) {
		float line = 0.5 + 0.5 * sin(FRAGCOORD.y * 2.09);
		col *= 1.0 - 0.13 * line;
		vec2 d = SCREEN_UV - 0.5;
		col *= 1.0 - 0.55 * dot(d, d);
	}
	COLOR = vec4(col, 1.0);
}
