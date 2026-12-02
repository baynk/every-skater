shader_type canvas_item;
// The logo of Every, with its script E written as far as `far` (0: not begun, 1: all of it). Nothing else of it is touched.

uniform sampler2D stroke : filter_linear;
uniform float far = 1.0;

void fragment() {
	float ink = texture(TEXTURE, UV).a;
	float o = texture(stroke, UV).r * 255.0;
	float there = 1.0 - smoothstep(far - 0.006, far + 0.006, (o - 1.0) / 254.0);
	COLOR = vec4(COLOR.rgb, COLOR.a * ink * mix(1.0, there, step(0.5, o)));
}
