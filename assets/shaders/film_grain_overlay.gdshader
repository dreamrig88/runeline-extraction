shader_type canvas_item;
render_mode unshaded;

uniform float strength : hint_range(0.0, 0.05) = 0.024;
uniform float preview_frame = -1.0;

float hash21(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

// Smooth C1 bilinear value noise — eliminates harsh 1px digital salt-and-pepper static.
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	vec2 px = FRAGCOORD.xy;
	// Stationary cold-pressed cotton-rag paper tooth at two natural deckle weave angles.
	vec2 r1 = vec2(px.x * 0.945 - px.y * 0.326, px.x * 0.326 + px.y * 0.945);
	vec2 r2 = vec2(-px.x * 0.292 - px.y * 0.956, px.x * 0.956 - px.y * 0.292);
	float rag_cloud = vnoise(r1 * 0.064 + vec2(11.3, 4.7)) - 0.5;
	float rag_weave = 0.55 * (vnoise(r1 * vec2(0.31, 0.10)) - 0.5)
			+ 0.45 * (vnoise(r2 * vec2(0.28, 0.11) + vec2(37.2, 19.8)) - 0.5);
	float rag = 0.52 * rag_cloud + 0.48 * rag_weave;

	// Slow-breathing analog 35mm silver-halide emulsion clumps (smooth triangular bell curve).
	float frame = preview_frame < 0.0 ? floor(TIME * 8.0) : preview_frame;
	vec2 shift = mod(frame, 251.0) * vec2(19.37, 47.83);
	float silver_fine = vnoise(px * 0.62 + shift);
	float silver_soft = vnoise(px * 0.33 - shift * 0.73 + vec2(71.4, 29.1));
	float silver = (silver_fine + silver_soft) - 1.0;

	// Soft continuous archival pigment & paper tone (never binary 0/1 static!).
	// Because alpha-blend is base + a * (rgb - base), keeping rgb near warm-glacial
	// archival paper (0.74..0.96) leaves pure white snow velvety while sculpting midtones.
	float tone = clamp(0.5 + 0.34 * silver + 0.42 * rag, 0.0, 1.0);
	vec3 warm_shadow_rag = vec3(0.68, 0.74, 0.86);
	vec3 snow_highlight_rag = vec3(0.97, 0.985, 1.0);
	vec3 grain_rgb = mix(warm_shadow_rag, snow_highlight_rag, tone);

	float edge = smoothstep(0.30, 0.86, length(UV - 0.5));
	vec3 margin_wash = vec3(0.62, 0.74, 0.94);

	float grain_a = strength * (0.42 + 0.48 * abs(0.55 * silver + 0.75 * rag));
	float wash_a = strength * edge * 0.36;
	float total_a = grain_a + wash_a;
	vec3 rgb = (grain_rgb * grain_a + margin_wash * wash_a) / max(total_a, 0.0001);

	COLOR = vec4(rgb, clamp(total_a * COLOR.a, 0.0, 1.0));
}
