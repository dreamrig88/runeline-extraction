shader_type canvas_item;
render_mode unshaded;

// Self-contained analytical gl_compatibility (OpenGL 3.3 / WebGL 2) card foil & shard dissolve shader.
// u_mode: 0 = chamfered chassis plate, 1 = texture layer (frame/emblem/back/seal), 2 = top specular/prism sheen veil.
uniform float u_mode = 0.0;
uniform float u_rarity = 0.0; // 0 = WHITE, 1 = PURPLE, 2 = GOLD
uniform vec2 u_tilt = vec2(0.0, 0.0); // smoothed pointer tilt (-1..1)
uniform float u_hover = 0.0;
uniform float u_sweep = -0.5; // 0..1 scripted flash sweep
uniform float u_time = 0.0;
uniform float u_redline = 0.0; // 0..1 vermilion ember rim shift
uniform float u_dissolve = 0.0; // 0..1 crisp Voronoi shard dissolve
uniform vec2 u_rect_size = vec2(280.0, 398.0);

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// Analytical 2D Voronoi returning vec2(cell_id_hash, edge_distance_f2_minus_f1)
vec2 voronoi_shards(vec2 uv) {
	vec2 p = uv * vec2(7.0, 10.0);
	vec2 n = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float cid = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				cid = o.x * 0.65 + o.y * 0.35;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float cell_val = clamp(cid * 0.72 + uv.y * 0.28, 0.0, 1.0);
	float edge = sqrt(d2) - sqrt(d1);
	return vec2(cell_val, edge);
}

// Analytical Hypergryph 6-star prism dispersion (Champagne Gold -> Pearl -> Klein Blue -> Cyan -> Amethyst)
vec3 prism_lut(float t) {
	float x = fract(t);
	vec3 gold = vec3(0.961, 0.769, 0.318);
	vec3 pearl = vec3(1.000, 0.965, 0.863);
	vec3 klein = vec3(0.055, 0.180, 1.000);
	vec3 cyan = vec3(0.220, 0.780, 1.000);
	vec3 violet = vec3(0.545, 0.345, 1.000);
	if (x < 0.25) {
		return mix(gold, pearl, x * 4.0);
	} else if (x < 0.50) {
		return mix(pearl, klein, (x - 0.25) * 4.0);
	} else if (x < 0.75) {
		return mix(klein, mix(cyan, violet, 0.5), (x - 0.50) * 4.0);
	}
	return mix(violet, gold, (x - 0.75) * 4.0);
}

// Chamfer distance matching Blender 384x544 frames (TR/BL 42px, TL/BR 14px, outer pad 9px)
float chamfer_mask(vec2 uv, vec2 sz, out float edge_dist) {
	vec2 px = uv * max(sz, vec2(16.0, 16.0));
	vec2 pad = sz * vec2(0.026, 0.018);
	vec2 inner = max(sz - pad * 2.0, vec2(8.0, 8.0));
	vec2 q = px - pad;
	float c_big = min(inner.x, inner.y) * 0.118;
	float c_sml = min(inner.x, inner.y) * 0.042;
	float d_rect = min(min(q.x, q.y), min(inner.x - q.x, inner.y - q.y));
	float d_tr = ((inner.x - q.x) + q.y - c_big) * 0.7071;
	float d_bl = (q.x + (inner.y - q.y) - c_big) * 0.7071;
	float d_tl = (q.x + q.y - c_sml) * 0.7071;
	float d_br = ((inner.x - q.x) + (inner.y - q.y) - c_sml) * 0.7071;
	edge_dist = min(d_rect, min(min(d_tr, d_bl), min(d_tl, d_br)));
	return smoothstep(-0.75, 0.75, edge_dist);
}

void fragment() {
	vec2 uv = UV;
	float edge_d = 10.0;
	float cmask = chamfer_mask(uv, u_rect_size, edge_d);
	float rim = 1.0 - smoothstep(1.5, 11.0, edge_d);

	// Analytical brushed titanium / ceramic micro-tooth
	float aniso = sin(uv.y * 260.0 + sin(uv.x * 38.0) * 1.4) * 0.5 + 0.5;
	float micro = fract(sin(dot(floor(uv * u_rect_size * 0.5), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;

	// Pointer-driven 2.5D specular sweep axis + scripted flip sweep
	float diag = uv.x * 0.76 + uv.y * 0.54;
	float tilt_pos = 0.65 + u_tilt.x * 0.42 + u_tilt.y * 0.28;
	float spec_band = 1.0 - smoothstep(0.0, 0.26, abs(diag - tilt_pos));
	float spec_core = 1.0 - smoothstep(0.0, 0.075, abs(diag - tilt_pos));
	float flip_band = (u_sweep >= -0.25 && u_sweep <= 1.35)
		? (1.0 - smoothstep(0.0, 0.16, abs(diag - u_sweep * 1.35)))
		: 0.0;
	float idle_pos = mod(u_time * 0.24 + u_rarity * 0.37, 2.8) - 0.4;
	float idle_band = (1.0 - smoothstep(0.0, 0.19, abs(diag - idle_pos))) * (0.14 + 0.14 * u_rarity);

	// Rarity iridescent sheen color
	float is_purple = step(0.5, u_rarity) * step(u_rarity, 1.5);
	float is_gold = step(1.5, u_rarity);
	float is_white = 1.0 - step(0.5, u_rarity);

	vec3 white_sheen = mix(vec3(0.86, 0.90, 0.99), vec3(0.28, 0.44, 1.0), 0.28 + 0.25 * aniso);
	vec3 purple_sheen = mix(vec3(0.482, 0.306, 1.0), vec3(0.780, 0.640, 1.0), 0.45 + 0.55 * sin(diag * 7.5 + u_tilt.x * 3.2 + u_time * 1.4));
	float prism_phase = diag * 1.35 + u_tilt.x * 0.55 + u_tilt.y * 0.35 + aniso * 0.08 + u_time * 0.14;
	vec3 gold_prism = mix(vec3(0.961, 0.769, 0.318), prism_lut(prism_phase), 0.62);
	vec3 sheen_col = white_sheen * is_white + purple_sheen * is_purple + gold_prism * is_gold;

	// Gold Klein hologram edge sparkle
	float spark_wave = pow(max(0.0, sin(uv.y * 44.0 + u_time * 3.8 + u_tilt.x * 8.0) * sin(uv.x * 36.0 - u_time * 2.7 + u_tilt.y * 6.0)), 6.0);
	vec3 edge_sparkle = mix(vec3(0.055, 0.180, 1.0), vec3(0.98, 0.85, 0.48), 0.48) * spark_wave * rim * is_gold * (0.65 + 0.75 * u_hover);

	// Redline vermilion ember rim shift
	float rl_pulse = 0.65 + 0.35 * sin(u_time * 5.2 + uv.y * 4.0);
	vec3 redline_glow = mix(vec3(0.820, 0.149, 0.220), vec3(1.0, 0.48, 0.26), 0.32 * is_gold) * rim * u_redline * rl_pulse;

	vec4 out_col = vec4(0.0);
	if (u_mode < 0.5) {
		// Mode 0: Card Chassis Plate
		vec3 w_bg = mix(vec3(0.957, 0.945, 0.918), vec3(0.902, 0.882, 0.843), uv.y);
		w_bg = mix(w_bg, vec3(0.992, 0.953, 0.886), u_redline * 0.65);
		vec3 p_bg = mix(vec3(0.114, 0.125, 0.192), vec3(0.067, 0.075, 0.122), uv.y);
		vec3 g_bg = mix(vec3(0.078, 0.090, 0.137), vec3(0.039, 0.055, 0.090), uv.y);
		vec3 base = w_bg * is_white + p_bg * is_purple + g_bg * is_gold;

		// Subtle radial vignette light behind emblem window
		vec2 well_d = (uv - vec2(0.5, 0.34)) * vec2(1.15, 1.45);
		float radial = exp(-dot(well_d, well_d) * 3.8);
		vec3 rad_col = vec3(1.0) * 0.08 * is_white
			+ vec3(0.482, 0.306, 1.0) * 0.24 * is_purple
			+ mix(vec3(0.961, 0.769, 0.318), vec3(0.055, 0.180, 1.0), 0.36) * 0.26 * is_gold;
		base += rad_col * radial + (aniso - 0.5) * mix(0.016, 0.036, 1.0 - is_white) + micro * 0.018;

		float sheen_amp = mix(0.09, 0.22, u_hover) * (is_white * 0.55 + is_purple * 1.05 + is_gold * 1.35);
		base += sheen_col * (spec_band * sheen_amp + idle_band * 0.35 + flip_band * 0.55);
		base += edge_sparkle + redline_glow * 0.82;
		out_col = vec4(base, COLOR.a * cmask);
	} else if (u_mode < 1.5) {
		// Mode 1: Texture layer (Blender 3D frame, emblem, seal, card_back)
		vec4 tex = texture(TEXTURE, uv) * COLOR;
		float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		float metal_boost = mix(0.25, 1.0, smoothstep(0.18, 0.85, lum));
		float s_amp = (spec_band * (0.12 + 0.24 * u_hover) + spec_core * (0.14 * u_hover) + flip_band * 0.48 + idle_band * 0.26);
		s_amp *= (is_white * 0.45 + is_purple * 0.92 + is_gold * 1.25) * metal_boost;
		tex.rgb += sheen_col * s_amp + edge_sparkle * 0.9 + redline_glow * 0.70;
		out_col = tex;
	} else {
		// Mode 2: Top holographic specular ribbon & edge prism veil (attenuated over lower text zone)
		float text_quiet = mix(1.0, 0.16, smoothstep(0.48, 0.57, uv.y) * (1.0 - rim));
		float s = (spec_band * (0.10 + 0.22 * u_hover) + spec_core * (0.14 + 0.20 * u_hover) + flip_band * 0.58 + idle_band * 0.24) * text_quiet;
		s *= (is_white * 0.38 + is_purple * 0.78 + is_gold * 1.15);
		vec3 veil = sheen_col * s + vec3(1.0, 0.98, 0.92) * (spec_core * 0.14 * u_hover + flip_band * 0.35) * text_quiet + edge_sparkle * 1.2 + redline_glow * 0.65;
		float alpha = clamp(s * 0.58 + length(edge_sparkle) * 0.45 + length(redline_glow) * 0.38, 0.0, 0.72) * cmask * COLOR.a;
		out_col = vec4(veil / max(alpha, 0.08), alpha);
	}

	// Crisp analytical Voronoi shard dissolve (synchronized across chassis, frame, emblem, sheen!)
	if (u_dissolve > 0.001) {
		vec2 v = voronoi_shards(uv);
		float thresh = u_dissolve * 1.12;
		float shard_cut = v.x - v.y * 0.18;
		if (shard_cut < thresh) {
			discard;
		}
		float seam = 1.0 - smoothstep(0.0, 0.09, shard_cut - thresh);
		float crack = (1.0 - smoothstep(0.0, 0.06, v.y)) * smoothstep(0.0, 0.22, u_dissolve);
		vec3 burn_col = mix(vec3(0.055, 0.180, 1.0), sheen_col, 0.55) * 1.65 + vec3(0.45, 0.65, 1.0);
		out_col.rgb = mix(out_col.rgb, burn_col, clamp(seam + crack * 0.45, 0.0, 1.0));
		out_col.a = max(out_col.a, seam * cmask);
	}

	COLOR = out_col;
}
