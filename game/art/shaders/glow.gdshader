shader_type spatial;
render_mode specular_schlick_ggx;
// The glass of a lamp that is on: brightest over the bulb.
uniform vec3 glow_col = vec3(1.0, 0.78, 0.52);
uniform float energy = 5.0;

void fragment() {
	float f = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = vec3(0.35, 0.30, 0.22);
	// some burn in a colour of their own (tools/art/lamps.py): mercury, red
	vec3 c = COLOR.r + COLOR.g + COLOR.b > 0.1 ? COLOR.rgb : glow_col;
	EMISSION = c * energy * mix(0.35, 1.0, f * f);
	ROUGHNESS = 0.25;
}
