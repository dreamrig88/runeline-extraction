shader_type canvas_item;
render_mode unshaded;

uniform float surface_mode = 0.0; // 0=alabaster, 1=titanium, 2=klein, 3=amber
uniform float hover = 0.0;
uniform float sweep_time = 0.0;
uniform float chamfer = 9.0;
uniform float accent_left = 1.0;
uniform vec2 rect_size = vec2(220.0, 56.0);
uniform sampler2D tex_grain : repeat_enable, filter_linear_mipmap;

void fragment() {
	vec2 px = UV * max(rect_size, vec2(8.0, 8.0));
	vec2 far = rect_size - px;
	float plane = clamp(0.72 * UV.y + 0.28 * UV.x, 0.0, 1.0);

	// Seamless StudioKit texture micro-grain (zero raw random noise speckles)
	vec2 tile_uv = px / 220.0;
	float grain = texture(tex_grain, tile_uv).r - 0.5;
	float hairline_wave = sin(px.y * 1.047) * 0.004;

	// Surface palettes (Arknights / Endfield tech-editorial harmony with Klein blue)
	vec3 col_light = mix(vec3(0.961, 0.965, 0.949), vec3(0.902, 0.918, 0.941), plane);
	vec3 col_dark = mix(vec3(0.055, 0.086, 0.153), vec3(0.094, 0.145, 0.251), plane);
	vec3 col_klein = mix(vec3(0.055, 0.180, 0.996), vec3(0.024, 0.086, 0.635), plane);
	vec3 col_amber = mix(vec3(0.145, 0.114, 0.067), vec3(0.086, 0.071, 0.047), plane);

	vec3 base = col_light;
	if (surface_mode > 0.5 && surface_mode < 1.5) {
		base = col_dark;
	} else if (surface_mode >= 1.5 && surface_mode < 2.5) {
		base = col_klein;
	} else if (surface_mode >= 2.5) {
		base = col_amber;
	}

	float grain_amp = (surface_mode < 0.5) ? 0.055 : 0.075;
	base += grain * grain_amp + hairline_wave;

	// Diagonal optical sheen & interactive hover sweep
	float axis = dot(UV, vec2(0.84, 0.54));
	float sweep_pos = mod(sweep_time * 0.26, 2.2) - 0.3;
	float idle_gleam = (1.0 - smoothstep(0.0, 0.22, abs(axis - sweep_pos))) * ((surface_mode >= 1.5 && surface_mode < 2.5) ? 0.085 : 0.032);
	float hover_gleam = (1.0 - smoothstep(0.0, 0.24, abs(axis - mix(-0.3, 1.55, hover)))) * hover * 0.16;
	base += mix(vec3(0.06, 0.12, 0.26), vec3(0.24, 0.56, 0.98), clamp(surface_mode, 0.0, 1.0)) * (idle_gleam + hover_gleam);
	base += vec3(0.03, 0.07, 0.18) * hover;

	// Top-right & bottom-left architectural 45-degree chamfer distance field
	float tr_cut = (rect_size.x - px.x) + px.y;
	float bl_cut = px.x + (rect_size.y - px.y);
	float d_chamfer = min(tr_cut, bl_cut);
	float alpha_mask = (chamfer > 0.5) ? smoothstep(chamfer - 0.75, chamfer + 0.75, d_chamfer) : 1.0;

	// Perimeter + chamfer bevel hairline stroke
	float d_rect = min(min(px.x, px.y), min(far.x, far.y));
	float d_edge = (chamfer > 0.5) ? min(d_rect, (d_chamfer - chamfer) * 0.7071) : d_rect;
	float border_mask = 1.0 - smoothstep(0.75, 1.55, d_edge);

	vec3 border_col = (surface_mode < 0.5)
		? mix(vec3(0.11, 0.18, 0.33), vec3(0.055, 0.18, 0.996), hover * 0.85)
		: ((surface_mode >= 2.5) ? vec3(0.90, 0.72, 0.34) : mix(vec3(0.28, 0.42, 0.68), vec3(0.42, 0.84, 1.0), hover));
	base = mix(base, border_col, border_mask * ((surface_mode < 0.5) ? 0.42 : 0.72));

	// Subtle top inner specular highlight
	float top_spec = (1.0 - smoothstep(0.8, 2.0, abs(px.y - 1.5))) * step(px.x, rect_size.x - chamfer - 4.0);
	base += ((surface_mode < 0.5) ? vec3(0.04) : vec3(0.14, 0.22, 0.36)) * top_spec;

	// Leading index bar (left 3px telemetry accent strip)
	if (accent_left > 0.5) {
		float lead = (1.0 - step(3.0, px.x)) * step(2.0, px.y) * step(px.y, rect_size.y - chamfer - 2.0);
		vec3 lead_col = (surface_mode >= 2.5)
			? vec3(0.92, 0.74, 0.34)
			: ((surface_mode >= 1.5 && surface_mode < 2.5) ? vec3(0.55, 0.92, 1.0) : vec3(0.055, 0.18, 0.996));
		base = mix(base, lead_col, lead * (0.85 + 0.15 * hover));
	}

	float out_alpha = COLOR.a * alpha_mask * ((surface_mode < 0.5) ? mix(0.94, 0.985, hover) : 0.975);
	COLOR = vec4(base, out_alpha);
}
