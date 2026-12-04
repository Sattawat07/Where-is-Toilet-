shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

varying vec2 water_position;

void vertex() {
	water_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float wave_a = sin(water_position.x * 3.6 + water_position.y * 1.1 + TIME * 1.3);
	float wave_b = sin(water_position.y * 4.2 - water_position.x * 0.8 - TIME * 0.9);
	float highlight = smoothstep(0.55, 0.9, wave_a * wave_b);
	ALBEDO = vec3(0.78, 0.94, 1.0);
	ALPHA = highlight * 0.18;
}
