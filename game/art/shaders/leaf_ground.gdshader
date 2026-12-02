shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;
// Fallen leaves. INSTANCE_CUSTOM.rgb is the baked light where the leaf lies; .a = atlas cell + 16 when lying on its face + tone / 2.
uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap;
uniform float cut = 0.45;
uniform vec4 trail[12];                // where wheels have just been: x, y, z, seconds ago (below 0: nothing)
uniform vec4 trail_v[12];              // and how fast they went (x, y, z)
uniform vec4 trail_box = vec4(0.0);    // a ball round all of that: centre, radius squared (0: nothing)
varying flat vec3 light_here;
varying flat vec3 tone;
varying vec2 auv;

void vertex() {
	float a = INSTANCE_CUSTOM.a;
	float k = floor(a);
	float flip = step(16.0, k);
	k -= 16.0 * flip;
	float t = fract(a) * 2.0;
	vec2 c = vec2(mod(k, 4.0), floor(k / 4.0));
	auv = (c + UV) * 0.25;
	light_here = INSTANCE_CUSTOM.rgb;
	float h = fract(t * 37.7);
	tone = vec3(t) * mix(vec3(1.0), vec3(0.92, 0.80, 0.72), h);
	tone = mix(tone, vec3(dot(tone, vec3(0.333))) * vec3(1.06, 1.0, 0.9), flip * 0.6);
	// a board going by lifts them, turns them over and lets them fall
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 away = vec3(0.0);
	float most = 0.0;
	vec3 off = at - trail_box.xyz;
	int n = dot(off, off) < trail_box.w ? 12 : 0;
	for (int i = 0; i < n; i++) {
		float age = trail[i].w;
		vec3 d = at - trail[i].xyz;
		if (age < 0.0 || age > 1.7 || abs(d.y) > 0.5 || dot(d.xz, d.xz) > 0.36) {
			continue;
		}
		float r = length(d.xz);
		float q = age / (0.20 + 0.14 * h);
		float f = q * exp(1.0 - q) * smoothstep(1.7, 1.2, age) * smoothstep(0.60, 0.08, r) * smoothstep(0.8, 5.0, length(trail_v[i].xz));
		if (f > most) {
			most = f;
			away = d / max(r, 0.02) * 0.16 + trail_v[i].xyz * 0.045;
			away.y = 0.07 + 0.24 * fract(h * 7.7);
		}
	}
	if (most > 0.001) {
		float turn = most * (2.0 + 5.0 * fract(h * 3.3)) * (fract(h * 11.3) < 0.5 ? -1.0 : 1.0);
		float c1 = cos(turn), s1 = sin(turn), c2 = cos(turn * 0.6), s2 = sin(turn * 0.6);
		mat3 m = mat3(vec3(c1, s1, 0.0), vec3(-s1, c1, 0.0), vec3(0.0, 0.0, 1.0)) * mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c2, s2), vec3(0.0, -s2, c2));
		VERTEX = m * VERTEX;
		NORMAL = m * NORMAL;
		VERTEX += inverse(mat3(MODEL_MATRIX)) * (away * most);
	}
}

void fragment() {
	vec4 a = texture(tex, auv);
	ALPHA = a.a;
	ALPHA_SCISSOR_THRESHOLD = cut;
	vec3 alb = a.rgb;
	float l = dot(alb, vec3(0.3, 0.6, 0.1));
	alb = mix(vec3(l) * vec3(1.15, 0.98, 0.8), alb, 0.62) * tone * 0.78;
	ALBEDO = alb;
	ROUGHNESS = 0.68;
	SPECULAR = 0.3;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	BACKLIGHT = alb * vec3(0.5, 0.4, 0.2);
	IRRADIANCE = vec4(light_here, 1.0);
}
