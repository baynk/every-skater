shader_type spatial;
// Wet patches (tools/art/puddles.py): the ground darker where it is damp, a film of water in the middle that mirrors what stands round it, as photographed from there.
// COLOR.r which one; UV -1..1 across it; UV2 metres from its middle.
render_mode blend_premul_alpha, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2DArray mirror : repeat_disable, filter_linear_mipmap;
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D waves : repeat_enable, filter_linear_mipmap;
// whoever rides, as world.gdshaderinc has him, and the light on him: he lies in the water too
uniform vec4 body[25];
uniform vec3 body_light = vec3(0.4);
varying vec3 wpos;

// what of him a ray meets: rgb what he looks like there, a how much of it
vec4 him_in(vec3 p, vec3 d) {
	if (body[0].w <= 0.0) {
		return vec4(0.0);
	}
	vec3 c = body[0].xyz - p;
	float hc = dot(c, d);
	if (hc < 0.0 || dot(c, c) - hc * hc > body[0].w * body[0].w) {
		return vec4(0.0);
	}
	vec4 best = vec4(0.0);
	float near = 1e6;
	for (int i = 2; i < 12; i++) {
		vec4 a = body[i], t = body[i + 10];
		vec3 o = p - a.xyz;
		float od = dot(o, d), dt = dot(d, t.xyz), ot = dot(o, t.xyz);
		float s = clamp((ot - od * dt) / max(1.0 - dt * dt, 1e-3), 0.0, t.w);
		vec3 q = a.xyz + t.xyz * s - p;
		float h = dot(q, d);
		float k = length(q - d * h) / (a.w * (i == 11 ? 1.2 : 1.35));
		float cover = h > 0.0 ? 1.0 - smoothstep(0.82, 1.05, k) : 0.0;
		if (cover > 0.02 && h - a.w < near + 0.05) {
			near = min(near, h - a.w);
			// trunk, thighs, shins, forearms, feet, board
			vec3 col = i == 2 ? (s > t.w * 0.82 ? vec3(0.09, 0.07, 0.06) : vec3(0.52, 0.50, 0.44)) : i < 7 ? vec3(0.055, 0.085, 0.150) : i < 9 ? vec3(0.20, 0.115, 0.075) : i < 11 ? vec3(0.030, 0.030, 0.032) : vec3(0.10, 0.07, 0.045);
			best = vec4(mix(best.rgb, col * (0.55 + 0.45 * (1.0 - k * k)), cover), max(best.a, cover));
		}
	}
	return vec4(best.rgb * body_light, best.a);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float id = floor(COLOR.r * 255.0 + 0.5);
	vec2 w = wpos.xz;
	float n = texture(grunge, w * 0.17 + id * 0.37).g * 0.42 + texture(grunge, w * 0.55).r * 0.30 + texture(grunge, w * 2.1).a * 0.16 + texture(grunge, w * 5.3).g * 0.12;
	float r2 = dot(UV, UV);
	float h = n - 0.465 + 0.36 * (0.62 - r2);                     // how far under water the ground is there, roughly
	h -= smoothstep(0.75, 1.0, r2);
	float damp = smoothstep(-0.10, -0.01, h);
	float film = smoothstep(0.0, 0.035, h);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	// hardly a ripple
	vec2 q = (texture(waves, w * 0.9 + TIME * vec2(0.013, 0.009)).xy + texture(waves, w * 1.7 - TIME * vec2(0.011, -0.015)).xy - 1.0) * 0.012;
	q += (texture(grunge, w * 7.0).rg - 0.5) * 0.10 * (1.0 - film);
	vec3 r = reflect(-v, normalize(vec3(q.x, 1.0, q.y)));
	r.y = max(r.y, 0.004);
	r = normalize(r);
	// it was photographed from the middle: what is seen from here at the distance of most of it
	vec3 d = vec3(UV2.x, 0.0, UV2.y);
	float dr = dot(d, r);
	float far = COLOR.g * 28.0;                                   // how far off most of what stands round it is
	vec3 e = d + r * (-dr + sqrt(max(dr * dr + far * far - dot(d, d), 0.0)));
	e.y = max(e.y, 0.0);
	e /= abs(e.x) + abs(e.y) + abs(e.z);
	vec3 m = textureLod(mirror, vec3(vec2(e.x + e.z, e.x - e.z) * 0.5 + 0.5, id), mix(4.0, 0.3, film)).rgb;
	vec4 hb = him_in(wpos, r);
	m = mix(m, hb.rgb, hb.a * film);
	float nv = clamp(v.y, 0.02, 1.0);
	float f = 0.02 + 0.98 * pow(1.0 - nv, 5.0);
	f *= film + 0.22 * damp * (1.0 - film);
	float t = mix(1.0, mix(0.66, 0.52, film), damp) * (1.0 - f);
	ALBEDO = m * f;
	ALPHA = 1.0 - t;
}
