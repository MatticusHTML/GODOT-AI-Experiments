shader_type spatial;
// LOW-POLY FLAT SHADING. Every triangle gets one flat normal (computed from screen derivatives), so the facets show
// even on a smooth mesh. A touch of per-facet brightness noise sells the hand-faceted look.

uniform vec4 albedo : source_color = vec4(1.0);
uniform float facet_noise = 0.07;
varying vec3 vpos;

void vertex() {
	vpos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(vpos), dFdy(vpos)));
	if (dot(n, VIEW) < 0.0) {
		n = -n;
	}
	NORMAL = n;
	float h = fract(sin(dot(floor(n * 24.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	ALBEDO = albedo.rgb * (1.0 - facet_noise + facet_noise * 2.0 * h);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
