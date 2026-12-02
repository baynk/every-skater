shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, world_vertex_coords;
// A wire never thinner than a pixel; what it lacks in width it gives up in cover. NORMAL: its direction. UV: side, radius.
uniform vec3 col = vec3(0.030, 0.028, 0.026);
varying float cover;

void vertex() {
	vec3 to = CAMERA_POSITION_WORLD - VERTEX;
	float d = length(to);
	float px = 2.0 * d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float w = max(UV.y, 0.62 * px);
	cover = clamp(UV.y / w, 0.0, 1.0);
	VERTEX += normalize(cross(NORMAL, to / d)) * UV.x * w;
}

void fragment() {
	ALBEDO = col;
	ALPHA = cover * 0.9;
}
