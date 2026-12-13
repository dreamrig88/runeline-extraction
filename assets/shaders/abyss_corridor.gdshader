shader_type canvas_item;

// Point · Line · Plane (点·线·面) Architectural Monochrome Void Backdrop.
// Clean deep obsidian planes, razor-fine structural hairlines, and subtle atmospheric silver dust.
uniform vec4 bg_top : source_color = vec4(0.028, 0.031, 0.039, 1.0);
uniform vec4 bg_mid : source_color = vec4(0.052, 0.058, 0.070, 1.0);
uniform vec4 bg_bot : source_color = vec4(0.024, 0.027, 0.034, 1.0);
uniform vec4 hair_col : source_color = vec4(0.86, 0.90, 0.95, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;
	// Matte charcoal architectural gradient (rests easily on the eyes)
	vec3 col = mix(bg_top.rgb, bg_mid.rgb, smoothstep(0.0, 0.45, uv.y));
	col = mix(col, bg_bot.rgb, smoothstep(0.45, 1.0, uv.y));

	// Subtle diagonal tonal plane split (Point-Line-Plane geometric rhythm)
	float diag = smoothstep(-0.02, 0.02, (uv.x * 0.75 + uv.y * 0.45) - 0.56);
	col += vec3(0.012, 0.014, 0.018) * diag;

	// Ultra-fine technical grid hairlines (very restrained alpha)
	vec2 grid = fract(uv * vec2(16.0, 9.0));
	float gx = smoothstep(0.988, 1.0, grid.x);
	float gy = smoothstep(0.988, 1.0, grid.y);
	col += hair_col.rgb * max(gx, gy) * 0.028;

	// Sparse floating atmospheric ash points
	vec2 dust_uv = uv * vec2(26.0, 15.0) + vec2(TIME * 0.06, -TIME * 0.04);
	vec2 id = floor(dust_uv);
	vec2 f = fract(dust_uv) - 0.5;
	float rnd = hash21(id);
	if (rnd > 0.86) {
		float d = length(f - (vec2(rnd, fract(rnd * 17.3)) - 0.5) * 0.45);
		float speck = smoothstep(0.08, 0.01, d) * (0.35 + 0.65 * sin(TIME * 1.6 + rnd * 20.0));
		col += hair_col.rgb * speck * 0.09;
	}

	COLOR = vec4(col, 1.0);
}
