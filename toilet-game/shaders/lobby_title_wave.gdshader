shader_type canvas_item;

uniform float amplitude = 0.0;

void vertex() {
	float phase = TAU * (VERTEX.x / 176.0 - TIME / 2.4);
	VERTEX.y += sin(phase) * amplitude;
}
