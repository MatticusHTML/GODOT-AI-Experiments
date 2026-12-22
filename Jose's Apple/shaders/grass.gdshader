shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
#include "wind.gdshaderinc"

uniform bool flower = false;
uniform bool painted = false; // true for plants placed with the Terrain3D tool
varying vec4 info;
varying vec4 vc;

void vertex() {
	info = INSTANCE_CUSTOM;
	if (painted) {
		vec2 g = MODEL_MATRIX[3].xz;
		info.x = fract(sin(dot(g, vec2(12.9898, 78.233))) * 43758.5453);
		info.y = clamp(0.5 + 0.3 * sin(g.x * 1.1 + 2.0 * sin(g.y * 0.7)) + 0.25 * sin(g.y * 1.7 + g.x * 0.5), 0.0, 1.0);
	}
	vc = COLOR;
	float h = flower ? 0.6 : UV.y;
	if (flower) h = clamp(VERTEX.y - MODEL_MATRIX[3].y, 0.0, 0.2) * 5.0;
	vec3 o = MODEL_MATRIX[3].xyz;
	float s = sin(wind_time * 1.7 + o.x * 0.9 + o.z * 0.6) + 0.5 * sin(wind_time * 3.9 + o.x * 3.1 + info.x * 6.0);
	VERTEX.xz += vec2(0.032, 0.014) * s * h * h * wind_gust;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), flower ? 0.4 : 0.8));
}

void fragment() {
	vec3 c;
	if (flower) {
		c = mix(vec3(0.16, 0.30, 0.05), vec3(0.95, 0.94, 0.90), vc.r);
		c = mix(c, vec3(0.95, 0.62, 0.05), vc.g);
		AO = 1.0;
	} else {
		vec3 tip = mix(vec3(0.16, 0.37, 0.04), vec3(0.30, 0.48, 0.07), info.y * 0.6 + vc.r * 0.4);
		c = mix(vec3(0.045, 0.12, 0.02), tip, smoothstep(0.0, 0.95, UV.y));
		c = mix(c, vec3(0.62, 0.60, 0.24), step(0.93, fract(vc.r * 7.3 + info.x)) * UV.y * 0.7);
		AO = mix(0.35, 1.0, UV.y);
		AO_LIGHT_AFFECT = 0.3;
	}
	ALBEDO = c;
	BACKLIGHT = c * 0.55;
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
