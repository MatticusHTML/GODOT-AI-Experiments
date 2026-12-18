shader_type spatial;
render_mode unshaded;
// Synthwave neon grid for the ground far below the road.

uniform vec4 color : source_color = vec4(1.0, 0.2, 0.8, 1.0);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 cell = world.xz / 20.0;
	vec2 g = abs(fract(cell - 0.5) - 0.5) / fwidth(cell);
	float line = 1.0 - min(min(g.x, g.y) / 1.5, 1.0);
	ALBEDO = color.rgb * line * 0.55;
}
