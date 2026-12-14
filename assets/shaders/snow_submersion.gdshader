shader_type canvas_item;
render_mode unshaded;

// All motion follows the same clock as the particles, including paused previews.
uniform float progress : hint_range(0.0, 2.0) = 0.0;

float hash21(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float field(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float value = 0.0;
	float weight = 0.53;
	for (int i = 0; i < 5; i++) {
		value += field(p) * weight;
		p = mat2(vec2(1.72, 1.1), vec2(-1.1, 1.72)) * p + vec2(9.4, 6.2);
		weight *= 0.48;
	}
	return value;
}

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float t = progress;
	if (t <= 0.0) {
		// A cool veil along the very outside of the idle paper.
		COLOR = vec4(0.76, 0.86, 0.98, 0.18 * smoothstep(0.31, 0.75, length(uv)));
	} else {
		float opening = max(t - 1.0, 0.0);
		float wind = t + 0.15 * sin(t * 3.14159);
		vec2 p = uv * vec2(4.4, 3.5);
		p.y += 0.23 * p.x + 0.26 * sin(p.x * 1.4 - wind * 3.0);
		p.x -= wind * 3.6 + 0.6 * p.y;
		float roll = field(p * 0.94 + wind);
		float snow = fbm(p + vec2(roll * 1.5, roll - wind));
		float curls = fbm(p * vec2(1.7, 3.1) + snow * 2.6);
		float turbulence = (snow - 0.5) * 0.53 + (curls - 0.5) * 0.22;
		float drift = 1.52 * t - 0.80 - 0.62 * uv.x + 0.52 * uv.y;
		float part = length(uv * vec2(0.94, 0.83)) + 0.18 - 1.13 * opening;
		float d = (t < 1.0 ? drift : part) + turbulence;
		float surge = smoothstep(0.0, 0.19, t) * (1.0 - smoothstep(1.83, 2.0, t));
		float peak = 1.0 - smoothstep(0.0, 0.20, abs(t - 1.0));
		float cover = mix(smoothstep(-0.18, 0.085, d), 1.0, peak);
		float fringe = (1.0 - smoothstep(0.0, 0.235, abs(d))) * (1.0 - peak);
		vec3 frost = mix(vec3(1.0), vec3(0.65, 0.82, 1.0), fringe * (1.0 - curls));
		float mist = 0.18 * smoothstep(0.31, 0.75, length(uv)) * (1.0 - smoothstep(0.0, 0.65, t));
		float opacity = cover * surge;
		float haze = mist * (1.0 - opacity);
		vec3 tint = (frost * opacity + vec3(0.76, 0.86, 0.98) * haze) / max(0.00001, opacity + haze);
		COLOR = vec4(tint, opacity + haze);
	}
}
