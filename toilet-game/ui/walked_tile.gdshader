shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, shadows_disabled;

uniform vec4 fill_color : source_color = vec4(0.22, 0.78, 0.50, 0.26);
uniform vec4 border_color : source_color = vec4(0.16, 0.64, 0.40, 0.78);
uniform float corner_radius = 0.14;
uniform float border_width = 0.055;

void fragment() {
	vec2 p = abs(UV - vec2(0.5)) - (vec2(0.5 - corner_radius));
	float dist = length(max(p, vec2(0.0))) + min(max(p.x, p.y), 0.0) - corner_radius;
	float outer_mask = 1.0 - smoothstep(-0.01, 0.01, dist);
	float inner_mask = 1.0 - smoothstep(-border_width - 0.01, -border_width + 0.01, dist);
	vec4 col = mix(border_color, fill_color, inner_mask);
	ALBEDO = col.rgb;
	ALPHA = col.a * outer_mask;
}
