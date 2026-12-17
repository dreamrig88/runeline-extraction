shader_type canvas_item;
render_mode unshaded;

// A short white overprint. Keep the etched shadows visible while the flash falls away.
void fragment() {
    float ink = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
    COLOR.rgb = mix(vec3(0.72, 0.86, 1.0), vec3(1.0), smoothstep(0.04, 0.45, ink));
}
