shader_type canvas_item;
// A flat picture turned into a little glass ball for the HUD. lost = 1 makes it grey and cracked.
uniform float lost = 0.0;
uniform vec4 ring : source_color = vec4(1.0);
uniform float me = 0.0;
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * 1.12; float r = length(p);
	float z = sqrt(max(1.0 - r * r, 0.0));
	vec3 c = texture(TEXTURE, 0.5 + p * 0.42 / (0.55 + 0.45 * z)).rgb;
	c *= 0.45 + 0.75 * clamp(dot(normalize(vec3(p, z)), normalize(vec3(-0.5, -0.65, 0.6))), 0.0, 1.0) + 0.25 * z;
	c += smoothstep(0.30, 0.05, length((p - vec2(-0.36, -0.46)) * vec2(1.0, 1.5))) * 0.85;
	c += ring.rgb * pow(r, 6.0) * 0.5;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	float cr = min(abs(p.x * 0.9 + p.y * 0.5 + 0.12 * sin(p.y * 9.0)), min(abs(p.x * 0.4 - p.y + 0.10 * sin(p.x * 11.0) - 0.1), abs(p.x + 0.3 * p.y - 0.4 + 0.08 * sin(p.y * 13.0))));
	c = mix(c, vec3(g * 0.30) * smoothstep(0.0, 0.07, cr), lost);
	float a = smoothstep(1.0, 0.95, r);
	float o = smoothstep(1.12, 1.08, r) * smoothstep(1.0, 1.03, r) * me;
	COLOR = vec4(mix(c, ring.rgb * 1.2, o), max(a, o));
}
