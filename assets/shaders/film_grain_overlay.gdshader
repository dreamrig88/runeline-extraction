shader_type canvas_item;
render_mode unshaded;

uniform float strength : hint_range(0.0, 0.05) = 0.027;
uniform float preview_frame = -1.0;

float hash21(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

void fragment() {
	vec2 px = floor(FRAGCOORD.xy);
	float frame = preview_frame < 0.0 ? floor(TIME * 10.0) : preview_frame;
	// Paper fibres stay fixed beneath the changing silver grain.
	float fibre = hash21(floor(vec2(px.x * 0.16, px.y + px.x * 0.07)));
	float grain = hash21(px + mod(frame, 251.0) * vec2(17.0, 43.0));
	float noise = (grain - 0.5) * 1.65 + (fibre - 0.5) * 0.35;
	float edge = smoothstep(0.26, 0.71, length(UV - 0.5));
	float ink = strength * (0.48 + 0.52 * abs(noise));
	float tint = strength * edge * 0.64;
	vec3 paper = vec3(0.53, 0.69, 0.96);
	vec3 rgb = (vec3(step(0.0, noise)) * ink + paper * tint) / max(ink + tint, 0.0001);
	COLOR = vec4(rgb, (ink + tint) * COLOR.a);
}
