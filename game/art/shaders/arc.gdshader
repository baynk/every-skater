shader_type spatial;
render_mode blend_add, unshaded, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// What glows in the rectifier's bulb: the arc's foot on the mercury, the stream up from it, a cloud in the dome, the arms that are at work (game/src/art/rectifier.gd). Told from how near the line of sight passes by.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 pool;
uniform vec3 spot;
uniform float level = 1.0;
uniform vec3 arms_a = vec3(0.5);
uniform vec3 arms_b = vec3(0.5);
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// how near a line of sight passes by a piece of a line (and how far off that is)
float by(vec3 ro, vec3 rd, vec3 a, vec3 b) {
	vec3 u = b - a, w = ro - a;
	float uu = dot(u, u), ud = dot(u, rd), wu = dot(w, u), wd = dot(w, rd);
	float den = max(uu - ud * ud, 1e-6);
	float t = clamp((wu - ud * wd) / den, 0.0, 1.0);
	vec3 p = a + u * t;
	float s = dot(p - ro, rd);
	return length(ro + rd * s - p);
}

void fragment() {
	vec3 ro = CAMERA_POSITION_WORLD;
	vec3 rd = normalize(wpos - ro);
	// nothing of it through what stands before it
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dz, 1.0);
	float far_ = length(q.xyz / q.w);
	float here = length(pool + vec3(0.0, 0.3, 0.0) - ro);
	float seen = smoothstep(-0.36, 0.02, far_ - here);
	vec3 top = pool + vec3(0.0, 0.46, 0.0);
	float d1 = by(ro, rd, spot, mix(spot, top, 0.45));
	float d2 = by(ro, rd, mix(spot, top, 0.4), top);
	vec3 rel = ro - top;
	float b = dot(rel, rd);
	float dome = length(rel - rd * b);
	float foot = length((ro - spot) - rd * dot(ro - spot, rd));
	vec3 c = vec3(0.0);
	c += vec3(0.80, 0.90, 1.0) * 9.0 * exp(-foot * foot / (0.0085 * 0.0085));
	c += vec3(0.50, 0.56, 1.0) * 1.1 * exp(-foot * foot / (0.035 * 0.035));
	c += vec3(0.58, 0.64, 1.0) * 2.6 * exp(-d1 * d1 / (0.020 * 0.020));
	c += vec3(0.42, 0.42, 1.0) * 1.3 * exp(-d2 * d2 / (0.060 * 0.060));
	c += vec3(0.36, 0.33, 0.95) * 0.85 * exp(-dome * dome / (0.165 * 0.165));
	for (int k = 0; k < 6; k++) {
		float w = k < 3 ? arms_a[k] : arms_b[k - 3];
		float e = TAU * (float(k) + 0.5) / 6.0;
		vec3 d = vec3(cos(e), 0.0, sin(e) * 0.86);
		vec3 a0 = pool + d * 0.02 + vec3(0.0, 0.30, 0.0), a1 = pool + d * 0.30 + vec3(0.0, 0.232, 0.0), a2 = pool + d * 0.342 + vec3(0.0, 0.10, 0.0);
		float m = min(by(ro, rd, a0, a1), by(ro, rd, a1, a2));
		c += mix(vec3(0.34, 0.32, 0.92), vec3(0.50, 0.54, 1.0), w) * w * 1.5 * exp(-m * m / (0.024 * 0.024));
	}
	ALBEDO = c * level * seen;
	ALPHA = 1.0;
}
