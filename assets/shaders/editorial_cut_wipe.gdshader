shader_type canvas_item;
// Full-res 60fps Hypergryph / P3R staggered 5-blade diagonal fracture wipe with RGB prism split,
// wet-ink edge tear (StudioKit InkPaint_152L), and Risograph halftone border. WebGL 2 safe.

uniform sampler2D prev_tex : hint_default_black, filter_linear, repeat_disable;
uniform sampler2D ink_tex : hint_default_white, filter_linear, repeat_enable;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float mode : hint_range(0.0, 1.0) = 0.0; // 0 = fracture OUT (prev visible -> gone), 1 = reveal IN (solid -> incoming visible)
uniform vec4 accent_col : source_color = vec4(0.055, 0.180, 1.000, 1.0);
uniform vec4 edge_col : source_color = vec4(0.953, 0.945, 0.922, 1.0);
uniform vec2 vp_size = vec2(1280.0, 720.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;
	float asp = vp_size.x / max(vp_size.y, 1.0);
	// Diagonal axis (-18 deg) split into 5 staggered architectural blades
	vec2 p = vec2((uv.x - 0.5) * asp, uv.y - 0.5);
	float rot_x = p.x * 0.945 - p.y * 0.326;
	float rot_y = p.x * 0.326 + p.y * 0.945;

	float bands = 5.0;
	float band_id = clamp(floor((rot_y + 0.62) / 1.24 * bands), 0.0, bands - 1.0);
	// Stagger order: center-out dramatic snap
	float stagger = abs(band_id - 2.0) * 0.09 + hash21(vec2(band_id, 7.1)) * 0.04;
	float t = clamp((progress - stagger) / max(0.001, 1.0 - 0.24), 0.0, 1.0);
	float e = mode < 0.5 ? (t * t * t) : (1.0 - pow(max(0.0001, 1.0 - t), 3.0));

	// Opposite slide directions per blade for explosive parallax feel
	float dir = mod(band_id, 2.0) < 0.5 ? 1.0 : -1.0;
	float ink_n = texture(ink_tex, uv * vec2(1.4, 1.1) + vec2(band_id * 0.23, 0.0)).r;
	float tear = (ink_n - 0.5) * 0.07;

	// Edge position along rotated diagonal
	float sweep = mode < 0.5 ? mix(-1.15, 1.35, e) : mix(-1.15, 1.35, e);
	float dist = (dir * rot_x + tear) - sweep;

	// Halftone screen along fracture lip
	vec2 ht_uv = uv * (vp_size / 7.5);
	float ht_dot = length(fract(ht_uv) - 0.5);
	float lip_mask = smoothstep(0.0, 0.12, abs(dist)) * (1.0 - smoothstep(0.0, 0.12, abs(dist)));
	float edge_zone = 1.0 - smoothstep(0.0, 0.032, abs(dist));
	float glow_zone = 1.0 - smoothstep(0.0, 0.11, abs(dist));

	if (mode < 0.5) {
		// OUT: Prev screenshot fractures & flies off with RGB chromatic aberration
		float visible_m = step(0.0, dist);
		if (visible_m < 0.5 && glow_zone < 0.01) {
			discard;
		}
		float slide_amt = e * 0.08 * dir;
		float zoom = 1.0 - e * 0.05;
		vec2 suv = (uv - 0.5) * zoom + 0.5 + vec2(slide_amt, -slide_amt * 0.30);
		float ca = (0.003 + 0.022 * glow_zone) * (0.35 + e);
		vec3 col;
		col.r = texture(prev_tex, clamp(suv + vec2(ca, 0.0), 0.0, 1.0)).r;
		col.g = texture(prev_tex, clamp(suv, 0.0, 1.0)).g;
		col.b = texture(prev_tex, clamp(suv - vec2(ca, 0.0), 0.0, 1.0)).b;
		// Halftone ink fringe burning inside lip
		float ht = step(ht_dot, (1.0 - smoothstep(0.0, 0.085, dist)) * 0.55) * visible_m;
		col = mix(col, accent_col.rgb, ht * 0.72 * smoothstep(0.02, 0.25, progress));
		// Razor bone-white & accent leading blade edge
		float a = visible_m;
		vec3 out_col = col;
		float core_line = 1.0 - smoothstep(0.0, 0.014, abs(dist));
		float blade_line = 1.0 - smoothstep(0.010, 0.036, abs(dist));
		out_col = mix(out_col, accent_col.rgb * 1.15, blade_line * 0.92);
		out_col = mix(out_col, edge_col.rgb, core_line * 0.95);
		a = max(a, max(blade_line * 0.96, core_line));
		COLOR = vec4(out_col, clamp(a, 0.0, 1.0));
	} else {
		// IN: Start solid obsidian-ink blades and slice OPEN to unveil incoming live screen
		float covered = step(0.0, dist);
		if (covered < 0.5 && glow_zone < 0.01) {
			discard;
		}
		vec3 base = vec3(0.028, 0.039, 0.068);
		float grain = (ink_n - 0.5) * 0.08;
		base += vec3(grain * 0.6, grain * 0.7, grain);
		// Halftone edge burning strictly along the retreating fracture lip
		float ht = step(ht_dot, (1.0 - smoothstep(0.0, 0.09, dist)) * 0.52) * covered;
		base = mix(base, accent_col.rgb * 0.85, ht * 0.55);
		float core_line = 1.0 - smoothstep(0.0, 0.012, abs(dist));
		float blade_line = 1.0 - smoothstep(0.008, 0.034, abs(dist));
		vec3 out_col = mix(base, accent_col.rgb * 1.2, blade_line * 0.88);
		out_col = mix(out_col, edge_col.rgb, core_line * 0.95);
		float a = max(covered * (1.0 - smoothstep(0.86, 1.0, progress)), max(blade_line * 0.95, core_line));
		COLOR = vec4(out_col, clamp(a, 0.0, 1.0));
	}
}
