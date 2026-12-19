shader_type spatial;
render_mode unshaded;
// NEON WIREFRAME. A dark body with glowing grid lines and a glowing rim. Unshaded, so it ignores lights and the
// glow in the Environment does the rest. Values above 1.0 are what bloom picks up.

uniform vec4 line_color : source_color = vec4(1.0, 0.2, 0.7, 1.0);
uniform vec4 fill_color : source_color = vec4(0.03, 0.0, 0.08, 1.0);
uniform float grid = 3.0;
uniform float width = 0.06;
uniform float glow = 2.2;
uniform bool world_space = false;
varying vec3 pos;

void vertex() {
	pos = world_space ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : VERTEX;
}

void fragment() {
	vec3 d = abs(fract(pos * grid) - 0.5);
	float edge = max(max(d.x, d.y), d.z);
	if (world_space) {
		edge = max(d.x, d.z);
	}
	float line = smoothstep(0.5 - width * 2.0, 0.5, edge);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = fill_color.rgb + line_color.rgb * glow * (line + fres * 0.8);
}
