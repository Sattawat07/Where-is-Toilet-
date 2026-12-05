shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_speed : hint_range(1.0, 12.0) = 4.5;
uniform vec4 tint_color : source_color = vec4(0.78, 0.14, 0.12, 1.0);

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	float dist = length(centered * vec2(1.0, 1.06));
	float pulse = 0.78 + 0.22 * sin(TIME * pulse_speed);
	float inner_start = mix(0.92, 0.66, intensity);
	float edge = smoothstep(inner_start, 1.42, dist);
	float alpha = edge * intensity * 0.56 * pulse;
	COLOR = vec4(tint_color.rgb, clamp(alpha, 0.0, 0.68));
}
