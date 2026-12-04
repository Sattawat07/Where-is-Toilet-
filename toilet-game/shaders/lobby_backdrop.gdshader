shader_type canvas_item;
render_mode unshaded;

void fragment() {
	float opacity = 1.0 - smoothstep(0.23, 0.64, UV.x);
	COLOR = vec4(1.0, 1.0, 1.0, opacity);
}
