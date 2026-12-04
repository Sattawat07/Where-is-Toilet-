shader_type canvas_item;
render_mode unshaded;

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 point = (UV - vec2(0.69, 0.50)) * vec2(aspect, 1.0);
	float radius = length(point);
	float halo = 1.0 - smoothstep(0.04, 0.73, radius);
	vec3 ink = vec3(0.035, 0.085, 0.080);
	vec3 spruce = vec3(0.125, 0.265, 0.218);
	vec3 color = mix(ink, spruce, halo);

	// Faint coordinates sit under the 3D preview and fade into the menu area.
	vec2 cell = abs(fract(point * 24.0 + 0.5) - 0.5);
	float grid = 1.0 - smoothstep(0.008, 0.037, min(cell.x, cell.y));
	float rings = 1.0 - smoothstep(0.001, 0.004, abs(radius - 0.43));
	rings += 1.0 - smoothstep(0.001, 0.004, abs(radius - 0.48));
	float pattern_mask = smoothstep(0.36, 0.51, UV.x);
	color += vec3(0.12, 0.21, 0.15) * (grid * 0.13 + rings * 0.28) * pattern_mask;
	COLOR = vec4(color, 1.0);
}
