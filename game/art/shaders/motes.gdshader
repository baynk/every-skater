shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, shadows_disabled, depth_draw_never, world_vertex_coords, skip_vertex_transform, fog_disabled;
// Dust that shows only where the sun comes in: a box of specks that wraps round the camera, tested against the room's sun map.
uniform sampler2D sunmap : filter_nearest, repeat_disable;
uniform vec3 su;
uniform vec3 sv;
uniform vec3 sd;
uniform vec4 so;
uniform vec2 ssize;
uniform vec3 lo;
uniform vec3 hi;
uniform vec3 sun_col = vec3(2.0);
uniform vec3 box = vec3(13.0, 7.0, 13.0);
varying vec3 col;

void vertex() {
	vec3 cam = CAMERA_POSITION_WORLD;
	vec4 r = INSTANCE_CUSTOM;
	float t = TIME;
	vec3 p = r.xyz * box + vec3(0.05, -0.015, 0.03) * t * (0.5 + r.w);
	p += vec3(sin(t * 0.31 + r.x * 50.0), sin(t * 0.23 + r.y * 50.0), cos(t * 0.27 + r.z * 50.0)) * 0.22;
	p = cam + mod(p - cam + box * 0.5, box) - box * 0.5;
	vec2 uv = (vec2(dot(p, su), dot(p, sv)) - so.xy) / ssize;
	float d = (-dot(p, sd) - so.z) / (so.w - so.z);
	vec2 m = textureLod(sunmap, uv, 0.0).rg;
	float s = step(d, m.r / max(m.g, 1e-4)) * m.g;
	s *= step(lo.x, p.x) * step(p.x, hi.x) * step(lo.y, p.y) * step(p.y, hi.y) * step(lo.z, p.z) * step(p.z, hi.z);
	vec3 to = p - cam;
	float dist = length(to);
	s *= smoothstep(0.25, 0.7, dist) * smoothstep(6.5, 4.5, dist);
	float c = dot(to / max(dist, 1e-3), sd);
	float g = 0.62;
	float ph = (1.0 - g * g) / pow(max(1.0 + g * g - 2.0 * g * c, 1e-3), 1.5) * 0.25 + 0.06;
	float real = mix(0.0009, 0.0024, r.w * r.w);
	float px = 2.0 * dist / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float w = max(real, px * 0.75);
	float twinkle = 0.55 + 0.45 * sin(t * (1.5 + 3.0 * r.x) + r.y * 40.0);
	col = sun_col * s * ph * twinkle * (real * real) / (w * w) * 1.6;
	vec3 q = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec2 k = UV * 2.0 - 1.0;
	VERTEX = q + vec3(k * w, 0.0) * step(1e-5, s);
	if (s <= 0.0) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	}
}

void fragment() {
	vec2 k = UV * 2.0 - 1.0;
	float f = smoothstep(1.0, 0.2, dot(k, k));
	ALBEDO = col * f;
	ALPHA = 1.0;
}
