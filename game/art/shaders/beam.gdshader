shader_type spatial;
render_mode blend_add, unshaded, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// The rectifier's light in the damp air before its bars (game/src/art/rectifier.gd): from the arc through the opening, in sheets between the bars that grow wide and soft as they go.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 src;
uniform vec3 lo;
uniform vec3 hi;
uniform vec2 open_lo;            // the opening, in the wall's face
uniform vec2 open_hi;
uniform float face = 9.5;
uniform float spacing = 0.088;
uniform vec3 col = vec3(0.0);
uniform float density = 0.030;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 ro = CAMERA_POSITION_WORLD;
	vec3 rd = normalize(wpos - ro);
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dz, 1.0);
	float tmax = length(q.xyz / q.w);
	vec3 inv = 1.0 / rd;
	vec3 ta = (lo - ro) * inv, tb = (hi - ro) * inv;
	vec3 tn = min(ta, tb), tf = max(ta, tb);
	float t0 = max(max(max(tn.x, tn.y), tn.z), 0.0);
	float t1 = min(min(min(tf.x, tf.y), tf.z), tmax);
	if (t1 <= t0 + 0.01) {
		discard;
	}
	const int STEPS = 8;
	float st = (t1 - t0) / float(STEPS);
	float fr = mod(floor(TIME * 60.0 + 0.5), 1024.0);
	float t = t0 + st * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))) + fr * 0.61803399);
	float lit = 0.0;
	for (int i = 0; i < STEPS; i++) {
		vec3 p = ro + rd * t;
		vec3 d = p - src;
		float k = (face - src.z) / min(d.z, -0.05);            // where the line from the arc to here goes through the bars
		vec2 w = src.xy + d.xy * k;
		float far_ = length(d);
		float soft = 0.05 + 0.16 * clamp(far_ / 7.0, 0.0, 1.0);          // (the arc is no point)
		vec2 e = smoothstep(open_lo - soft, open_lo + soft, w) * smoothstep(open_hi + soft, open_hi - soft, w);
		float bars = 0.5 + 0.5 * cos(6.2831853 * (w.x - open_lo.x - 0.5 * spacing) / (spacing * 2.0));
		float s = mix(1.0, smoothstep(0.35, 0.95, bars), mix(0.97, 0.72, clamp(far_ / 8.0, 0.0, 1.0)));
		float ph = 0.45 + 1.4 * pow(max(dot(rd, -d) / max(far_, 0.01), 0.0), 5.0);         // towards it one sees more of it
		lit += step(p.z, face) * e.x * e.y * s * ph / (0.9 + 0.16 * far_ * far_) * smoothstep(0.5, 2.5, t);
		t += st;
	}
	ALBEDO = col * lit * st * density;
	ALPHA = 1.0;
}
