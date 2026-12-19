shader_type spatial;
render_mode vertex_lighting, specular_disabled, cull_back;
// PS1 / N64 STYLE MATERIAL. Three of the classic tells:
//   1. VERTEX SNAPPING   vertices are rounded to a coarse screen grid, so models "swim" and wobble when they move
//   2. GOURAUD LIGHTING  lighting is computed per vertex (render_mode vertex_lighting) instead of per pixel
//   3. NEAREST TEXTURES  chunky, unfiltered texels (set the sampler to filter_nearest)
// Pair it with a small SubViewport (SubViewportContainer.stretch_shrink = 4) and shaders/post_style.gdshader mode 8
// for the limited color depth.  (The real PS1 also warped textures affinely; Godot has no 'noperspective' varying, so that one is not copied.)

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float uv_scale = 1.0;
uniform bool snap_enabled = true;
uniform float snap_resolution = 120.0;   // grid cells across the screen width, lower = wobblier

void vertex() {
	vec4 pos = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	if (snap_enabled) {
		vec2 grid = vec2(snap_resolution, snap_resolution * 0.5625);
		vec2 ndc = pos.xy / pos.w;
		ndc = floor(ndc * grid + 0.5) / grid;
		pos.xy = ndc * pos.w;
	}
	POSITION = pos;
	UV = UV * uv_scale;
}

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb * tint.rgb;
	ROUGHNESS = 1.0;
}
