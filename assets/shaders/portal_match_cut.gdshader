shader_type canvas_item;
render_mode unshaded;

// Spatial Match-Cut Portal (mode = 0) & Luminous Defocus Return Crossfade (mode = 1).
// GL Compatibility / WebGL 2 safe.
uniform float mode : hint_range(0.0, 1.0) = 0.0;
uniform vec2 center = vec2(0.500, 0.4854);
uniform float dim_amount : hint_range(0.0, 1.0) = 0.0;
uniform float portal_radius : hint_range(0.0, 1.8) = 0.0;
uniform float rim_glow : hint_range(0.0, 1.0) = 0.0;
uniform float veil_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float portal_rot = 0.0;
uniform sampler2D dissolve_tex : repeat_enable, filter_linear;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;

float sd_hexagon(vec2 p, float r) {
	const vec3 k = vec3(-0.866025404, 0.5, 0.577350269);
	p = abs(p);
	p -= 2.0 * min(dot(k.xy, p), 0.0) * k.xy;
	p -= vec2(clamp(p.x, -k.z * r, k.z * r), r);
	return length(p) * sign(p.y);
}

vec2 rot2(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / max(SCREEN_PIXEL_SIZE.x, 0.0001);
	vec2 p = (UV - center) * vec2(aspect, 1.0);
	float dist_c = length(p);

	if (mode > 0.5) {
		// Mode 1: Fast luminous snow-defocus crossfade returning to 2.5D Home.
		vec2 px = SCREEN_PIXEL_SIZE * (3.6 * veil_alpha);
		vec3 blur_col = texture(screen_tex, SCREEN_UV).rgb * 0.28;
		blur_col += texture(screen_tex, clamp(SCREEN_UV + vec2( px.x,  px.y), vec2(0.001), vec2(0.999))).rgb * 0.18;
		blur_col += texture(screen_tex, clamp(SCREEN_UV + vec2(-px.x,  px.y), vec2(0.001), vec2(0.999))).rgb * 0.18;
		blur_col += texture(screen_tex, clamp(SCREEN_UV + vec2( px.x, -px.y), vec2(0.001), vec2(0.999))).rgb * 0.18;
		blur_col += texture(screen_tex, clamp(SCREEN_UV + vec2(-px.x, -px.y), vec2(0.001), vec2(0.999))).rgb * 0.18;

		float iris = smoothstep(portal_radius - 0.26, portal_radius + 0.08, dist_c);
		float iris_mix = smoothstep(0.0, 0.025, portal_radius);
		float mask = clamp(veil_alpha * mix(1.0, iris, iris_mix), 0.0, 1.0);
		vec3 snow_veil = mix(blur_col, vec3(0.955, 0.972, 1.0), 0.78);
		float ring = (1.0 - smoothstep(0.0, 0.06, abs(dist_c - portal_radius))) * rim_glow * iris_mix;
		vec3 out_col = mix(snow_veil, vec3(0.055, 0.180, 1.0), ring * 0.42);
		COLOR = vec4(out_col, clamp(mask + ring * 0.35, 0.0, 1.0) * COLOR.a);
	} else {
		// Mode 0: Signature Icosahedral Polygon Match-Cut Portal into the Abyss.
		vec2 rp = rot2(p, portal_rot);
		float grain = texture(dissolve_tex, rp * 1.9 + vec2(portal_radius * 0.25, -portal_rot * 0.2)).r;
		float outer_hex = sd_hexagon(rp, max(portal_radius, 0.0001));
		float inner_hex = sd_hexagon(rot2(p, -portal_rot * 0.65), max(portal_radius * 0.88, 0.0001));

		// Pre-swap lock reticle around core (~0.215 aspect radius hugs the chrome icosahedron).
		float lock_r = mix(0.32, 0.16, dim_amount);
		float lock_hex = sd_hexagon(rot2(p, portal_rot * 1.3), lock_r);
		float open_mix = smoothstep(0.0, 0.035, portal_radius);

		vec3 klein = vec3(0.055, 0.180, 1.0);
		vec3 obsidian = vec3(0.036, 0.062, 0.145);
		vec3 platinum = vec3(0.945, 0.972, 1.0);

		// Phase A (0.00 -> 0.22s): Dim edges, ignite hexagonal Klein reticle, seal flash at midpoint.
		float vignette = smoothstep(0.14, 0.72, dist_c);
		float edge_dim = dim_amount * mix(0.24, 0.94, vignette);
		float lock_line = (1.0 - smoothstep(0.0, 0.012, abs(lock_hex))) * rim_glow;
		float lock_halo = (1.0 - smoothstep(0.0, 0.065, abs(lock_hex))) * rim_glow * 0.52;
		vec3 col_a = mix(obsidian, klein, lock_halo);
		col_a = mix(col_a, platinum, clamp(lock_line + veil_alpha * 0.92, 0.0, 1.0));
		float alpha_a = clamp(max(max(edge_dim, veil_alpha), lock_line + lock_halo * 0.65), 0.0, 1.0);

		// Phase B (0.22 -> 0.78s): Expanding faceted polygon reveals live Battlefield cleanly.
		float jitter = (grain - 0.5) * 0.024;
		float outside = smoothstep(-0.012, 0.022, outer_hex + jitter);
		float crisp_bevel = (1.0 - smoothstep(0.0, 0.014, abs(outer_hex))) * rim_glow;
		float klein_aura = (1.0 - smoothstep(0.0, 0.075, abs(outer_hex + 0.012))) * rim_glow;
		float facet_echo = (1.0 - smoothstep(0.0, 0.008, abs(inner_hex))) * rim_glow * 0.48;

		// Subtle refracted edge strip inside the opening polygon (NaN-safe radial direction).
		vec2 dir = p / max(dist_c, 0.0001);
		vec2 refract_uv = clamp(SCREEN_UV - dir * SCREEN_PIXEL_SIZE * (14.0 * klein_aura), vec2(0.001), vec2(0.999));
		vec3 refracted = texture(screen_tex, refract_uv).rgb;

		// Dark cobalt veil outside the polygon, dotted with subtle Risograph halftone shimmer.
		vec3 veil_col = mix(obsidian, vec3(0.075, 0.135, 0.305), grain * 0.36);
		vec3 rim_col = mix(klein, platinum, crisp_bevel * 0.85 + (1.0 - grain) * 0.20);
		vec3 col_b = mix(refracted, veil_col, outside);
		col_b = mix(col_b, rim_col, clamp(klein_aura * 0.78 + crisp_bevel + facet_echo, 0.0, 1.0));
		col_b = mix(col_b, platinum, veil_alpha * 0.92);

		float veil_mask = outside * dim_amount;
		float rim_mask = clamp(crisp_bevel + klein_aura * 0.72 + facet_echo, 0.0, 1.0);
		float alpha_b = clamp(max(max(veil_mask, rim_mask), veil_alpha), 0.0, 1.0);

		vec3 col = mix(col_a, col_b, open_mix);
		float alpha = mix(alpha_a, alpha_b, open_mix);
		COLOR = vec4(clamp(col, 0.0, 1.0), alpha * COLOR.a);
	}
}
