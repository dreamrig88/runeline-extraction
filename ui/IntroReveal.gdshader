shader_type canvas_item;
render_mode unshaded;

// Silky seamless hand-off from RL_IntroCinema final frame (exact home_world.png) into live HomeScreen.
uniform float elapsed = 0.0;
uniform float fade_start = 2.92;
uniform float fade_end = 3.36;

void fragment() {
	float fade = 1.0 - smoothstep(fade_start, fade_end, elapsed);
	COLOR.a *= fade;
}
