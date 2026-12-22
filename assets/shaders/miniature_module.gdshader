shader_type canvas_item;

// Deep-abyss specimen-box shader for Blender 5.3 miniature renders (`visual_asset_v1`).
// R = Klein Blue energy conduits/core, G = metallic sheen & thermal heat, B = gilded refinement trim.

uniform sampler2D mask_tex : hint_default_black;
uniform float power_progress : hint_range(0.0, 1.0) = 0.0;
uniform float heat_level : hint_range(0.0, 1.0) = 0.0;
uniform float gold_flash : hint_range(0.0, 1.0) = 0.0;
uniform float dormant_desat : hint_range(0.0, 1.0) = 0.0;
uniform float sweep_time = 0.0;

const vec3 KLEIN_BLUE = vec3(0.055, 0.180, 1.000);
const vec3 HEAT_EMBER = vec3(0.920, 0.235, 0.140);
const vec3 GILDED_GOLD = vec3(0.910, 0.769, 0.416);

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec3 mask = texture(mask_tex, UV).rgb;

	// Desaturate and subtly quiet dormant relics so power-on reads immediately.
	float luma = dot(base.rgb, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(base.rgb, vec3(luma) * vec3(0.84, 0.85, 0.87), dormant_desat * 0.55);

	// R channel: Klein Blue energy sweep climbing from lower-left conduit origin.
	float diag = clamp((UV.x * 0.45 + (1.0 - UV.y) * 0.55), 0.0, 1.0);
	float energize = smoothstep(diag - 0.14, diag + 0.06, power_progress * 1.16);
	float pulse = 0.88 + 0.12 * sin(sweep_time * 3.8 + UV.y * 6.0);
	col = mix(col, KLEIN_BLUE * pulse + col * 0.28, mask.r * energize * 0.92);

	// G channel: restrained cool specular lift and fire/overload thermal glow.
	col += vec3(0.07, 0.08, 0.10) * mask.g * power_progress;
	col = mix(col, HEAT_EMBER + col * 0.35, mask.g * heat_level * 0.62);

	// B channel: gilded accent kept subtle until refinement/overload gleam sweeps across.
	float sheen = smoothstep(0.65, 1.0, sin(sweep_time * 2.4 + UV.x * 8.0 + UV.y * 4.0) * 0.5 + 0.5);
	col += GILDED_GOLD * mask.b * (gold_flash * 0.85 + sheen * power_progress * 0.10);

	COLOR = vec4(col, base.a) * COLOR;
}
