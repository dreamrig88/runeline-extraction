shader_type canvas_item;
render_mode unshaded;

uniform float progress : hint_range(0.0, 2.0) = 0.0;
uniform sampler2D flow_tex : repeat_enable, filter_linear;
uniform sampler2D dissolve_tex : repeat_enable, filter_linear;
uniform sampler2D backdrop : hint_screen_texture, repeat_disable, filter_linear;

void fragment() {
	vec2 centered = UV - vec2(0.500, 0.4854);
	float t = clamp(progress, 0.0, 1.0);
	float aspect = SCREEN_PIXEL_SIZE.y / max(SCREEN_PIXEL_SIZE.x, 0.0001);
	vec2 p = vec2(centered.x * aspect, centered.y);

	// Natural upward-right polar gust axes + sweeping S-arc surge (eliminates straight diagonal ruler wipe).
	float along = dot(p, vec2(0.8988, -0.4384));
	float across = dot(p, vec2(0.4384, 0.8988));
	float s_curve = 0.24 * sin(across * 2.35 - 0.95 * t)
			+ 0.13 * cos(across * 3.80 + 0.65)
			- 0.18 * across * across;

	// Two-stage counter-drifting domain-warped curl advection (f(p + f(p))) from smooth cloud flow_tex.
	mat2 rot_a = mat2(vec2(0.9239, -0.3827), vec2(0.3827, 0.9239));
	mat2 rot_b = mat2(vec2(0.7986, 0.6018), vec2(-0.6018, 0.7986));
	vec2 uv_a = (rot_a * p) * vec2(0.56, 0.76) + vec2(-0.50 * t, 0.16 * t);
	vec2 uv_b = (rot_b * p) * vec2(1.08, 1.34) + vec2(-0.78 * t, -0.20 * t);

	vec2 q = vec2(
		texture(flow_tex, uv_a).r - 0.5,
		texture(flow_tex, uv_b + vec2(0.37, 0.61)).r - 0.5
	);
	vec2 r = vec2(
		texture(flow_tex, uv_a * 1.54 + q * 0.56 + vec2(-0.31 * t, 0.13 * t)).r - 0.5,
		texture(flow_tex, uv_b * 1.32 - q * 0.52 + vec2(0.16 * t, -0.24 * t)).r - 0.5
	);

	// Fine wind-stretched silk octave + heavily curl-sheared micro frost/paper tooth (zero polka-dot grid).
	float silk = texture(flow_tex, (rot_a * p) * vec2(1.75, 3.35) + r * 0.46 + vec2(-1.12 * t, 0.22 * t)).r;
	float wisp_fine = texture(flow_tex, (rot_b * p) * vec2(2.60, 1.90) - r * 0.38 + vec2(-0.84 * t, -0.15 * t)).r;
	float tooth_a = texture(dissolve_tex, (rot_a * p) * 4.85 + r * 0.70 + q * 0.36 - vec2(0.64 * t, 0.0)).r;
	float tooth_b = texture(dissolve_tex, (rot_b * p) * 6.25 - r * 0.64 + q * 0.30 + vec2(0.31, -0.50 * t)).r;
	float frost_tooth = 0.54 * tooth_a + 0.46 * tooth_b - 0.5;

	float billow = 0.52 * (q.x + 0.5) + 0.48 * (r.y + 0.5);
	float swirl = 0.56 * r.x - 0.44 * q.y;
	float plume_warp = s_curve + 0.52 * (billow - 0.5) + 0.32 * swirl + 0.16 * (silk - 0.5) + 0.08 * frost_tooth;

	// Paced surge: t=0.32 curls across left 'Ru', t=0.65 swirls translucently through 'Line', t=0.90 sculpts final drift.
	float front = mix(-1.44, 1.84, pow(t, 1.25));
	float d = front - along + plume_warp;
	float zenith = smoothstep(0.91, 1.0, t);

	// Three living optical strata: leading polar silk mist, wide translucent frost-cloud body, deep windlit snowpack.
	float silk_tendril = smoothstep(0.26, 0.86, 0.56 * silk + 0.44 * wisp_fine);
	float lead_silk = smoothstep(-0.56, 0.04, d + 0.24 * (silk - 0.5)) * silk_tendril;
	float frost_body = smoothstep(-0.28, 0.34, d);
	float deep_pack = smoothstep(0.10, 0.58, d);

	float raw_opacity = clamp(max(frost_body, lead_silk * 0.58) + 0.16 * deep_pack, 0.0, 1.0);
	float opacity = mix(raw_opacity * smoothstep(0.0, 0.08, t), 1.0, zenith);

	// Leading frost rim: fluid curl refraction + subtle cold crystal dispersion + wet calligraphy ink absorption.
	float rim = smoothstep(-0.46, -0.02, d) * (1.0 - smoothstep(0.05, 0.44, d)) * (1.0 - zenith);
	float crest_band = smoothstep(-0.22, 0.02, d) * (1.0 - smoothstep(0.04, 0.30, d)) * (1.0 - zenith);
	vec2 bend = (r * 0.72 + q * 0.28) * SCREEN_PIXEL_SIZE * (24.0 * rim);
	vec2 prism = normalize(r + vec2(0.001, -0.001)) * SCREEN_PIXEL_SIZE * (2.6 * rim);
	vec3 refracted;
	refracted.r = texture(backdrop, clamp(SCREEN_UV + bend + prism, vec2(0.001), vec2(0.999))).r;
	refracted.g = texture(backdrop, clamp(SCREEN_UV + bend, vec2(0.001), vec2(0.999))).g;
	refracted.b = texture(backdrop, clamp(SCREEN_UV + bend - prism, vec2(0.001), vec2(0.999))).b;

	float under_luma = dot(refracted, vec3(0.299, 0.587, 0.114));
	float ink_bleed = clamp((0.94 - under_luma) * 1.75, 0.0, 1.0) * rim;

	// Sculptural polar snow palette: crisp windlit ridges + watercolor glacial mist valleys (#C8DAF8 / #DCE8FF).
	vec3 snow_ridge = mix(vec3(0.988, 0.993, 1.0), vec3(1.0), smoothstep(0.76, 1.0, t));
	vec3 drift_valley = vec3(0.892, 0.928, 0.984);
	vec3 glacial_rim = vec3(0.745, 0.835, 0.972);
	vec3 wet_ink_wash = vec3(0.26, 0.46, 0.85);

	float cloud_relief = smoothstep(0.22, 0.82, 0.52 * billow + 0.30 * silk + 0.18 * wisp_fine);
	float valley_mask = (1.0 - cloud_relief) * (1.0 - 0.82 * zenith);

	vec3 snow_col = mix(snow_ridge, drift_valley, valley_mask * 0.78);
	snow_col = mix(snow_col, glacial_rim, crest_band * (0.62 - 0.36 * silk_tendril));
	snow_col = mix(snow_col, wet_ink_wash, ink_bleed * 0.48);
	snow_col = mix(snow_col, refracted, rim * (0.26 + 0.26 * ink_bleed));

	// Windlit snow ridge highlight & micro frost-crystal shimmer.
	float ridge_gleam = smoothstep(0.62, 0.92, cloud_relief) * smoothstep(-0.08, 0.32, d) * (1.0 - zenith);
	float crystal = smoothstep(0.28, 0.47, frost_tooth) * rim * 0.05;
	snow_col = clamp(snow_col + ridge_gleam * 0.022 + crystal + frost_tooth * 0.011 * (1.0 - zenith), vec3(0.0), vec3(1.0));

	COLOR = vec4(snow_col, clamp(opacity * COLOR.a, 0.0, 1.0));
}
