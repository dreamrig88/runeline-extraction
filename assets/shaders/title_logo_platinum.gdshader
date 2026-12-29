shader_type canvas_item;
render_mode unshaded;

// Remaps the cool metallic blue calligraphy script into luminous archival platinum
// with a subtle diagonal Klein-blue metallic sweep sheen. WebGL 2 safe.
uniform float time_sec = 0.0;
uniform float sheen_strength : hint_range(0.0, 1.0) = 0.55;
uniform vec4 bone_col : source_color = vec4(0.960, 0.949, 0.925, 1.0);
uniform vec4 klein_col : source_color = vec4(0.145, 0.340, 1.000, 1.0);
uniform vec4 brass_col : source_color = vec4(0.840, 0.675, 0.365, 1.0);

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	float lum = dot(src.rgb, vec3(0.299, 0.587, 0.114));
	// Preserve crisp cursive edge highlights while lifting navy body into platinum bone
	vec3 body = mix(bone_col.rgb * 0.90, vec3(1.0, 0.996, 0.985), clamp(lum * 1.15, 0.0, 1.0));
	// Subtle diagonal metallic sweep travelling across script every ~5.2s
	float band = fract(time_sec * 0.19) * 1.9 - 0.45;
	float diag = UV.x * 0.88 - UV.y * 0.28;
	float sweep = exp(-pow((diag - band) * 7.5, 2.0));
	float rim = exp(-pow((diag - (band - 0.09)) * 11.0, 2.0));
	vec3 out_col = mix(body, klein_col.rgb * 1.35 + vec3(0.25), rim * sheen_strength * 0.72);
	out_col = mix(out_col, vec3(1.0), sweep * sheen_strength * 0.85);
	out_col += brass_col.rgb * (0.04 * (1.0 - UV.y));
	COLOR = vec4(out_col, src.a * COLOR.a);
}
