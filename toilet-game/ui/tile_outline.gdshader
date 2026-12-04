shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec4 outline_color : source_color = vec4(0.98, 0.65, 0.27, 0.9);

void fragment() {
	float edge_distance = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float border = 1.0 - smoothstep(0.025, 0.055, edge_distance);
	ALBEDO = outline_color.rgb;
	ALPHA = outline_color.a * border;
}
