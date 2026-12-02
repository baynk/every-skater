shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The little dark under somebody who stands or sits there (people.gd)
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = dot(q, q);
	ALBEDO = vec3(1.0 - 0.62 * pow(max(1.0 - r, 0.0), 1.7));
}
