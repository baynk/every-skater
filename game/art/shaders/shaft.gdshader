shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_front, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Sunlight made visible by dust in a closed room. Marches the view ray through a baked sun map (the sun never moves).
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D sunmap : filter_linear_mipmap, repeat_disable;          // r distance along the sun ray (0..1) times g, g glass (0 where the sun does not come in): tools/art/shafts.py pack
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap;
uniform vec3 su;
uniform vec3 sv;
uniform vec3 sd;                 // towards the sun
uniform vec4 so;                 // a0, b0, t0, t1
uniform vec2 ssize;              // metres covered
uniform vec3 lo;
uniform vec3 hi;
uniform vec3 sun_col = vec3(1.75, 1.4, 1.03);
uniform float density = 0.020;
uniform float aniso = 0.55;
uniform vec3 haze = vec3(0.02);
uniform float haze_density = 0.006;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hg(float c, float g) {
	return (1.0 - g * g) / (12.566 * pow(max(1.0 + g * g - 2.0 * g * c, 1e-3), 1.5)) * 3.1416;
}

void fragment() {
	vec3 ro = CAMERA_POSITION_WORLD;
	vec3 rd = normalize(wpos - ro);
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dz, 1.0);
	vec3 vp = q.xyz / q.w;
	float tmax = length(vp);
	vec3 inv = 1.0 / rd;
	vec3 ta = (lo - ro) * inv, tb = (hi - ro) * inv;
	vec3 tn = min(ta, tb), tf = max(ta, tb);
	float t0 = max(max(max(tn.x, tn.y), tn.z), 0.0);
	float t1 = min(min(min(tf.x, tf.y), tf.z), tmax);
	if (t1 <= t0) {
		discard;
	}
	float L = t1 - t0;
	const int STEPS = 20;                              // what is between them the temporal upscaler fills in
	float st = L / float(STEPS);
	// where on its first step a ray begins: another place in every picture, so far apart from the last few (the golden section) that the mean of some of them is even
	float fr = mod(floor(TIME * 60.0 + 0.5), 1024.0);
	float j = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))) + fr * 0.61803399);
	float t = t0 + st * j;
	vec3 acc = vec3(0.0);
	float lit = 0.0;
	float w = 1.0;
	float soft = (so.w - so.z) / max(st * abs(dot(rd, sd)), 0.06);          // a step that only half is in the sun counts half
	// a step takes in a piece of the map: so much of it is averaged before, so that little is left to chance
	float lod = max(log2(st * length(vec2(dot(rd, su), dot(rd, sv))) / ssize.x * float(textureSize(sunmap, 0).x)) - 1.8, 0.0);
	for (int i = 0; i < STEPS; i++) {
		vec3 p = ro + rd * t;
		vec2 uv = (vec2(dot(p, su), dot(p, sv)) - so.xy) / ssize;
		float d = (-dot(p, sd) - so.z) / (so.w - so.z);
		vec2 m = textureLod(sunmap, uv, lod).rg;
		// dust is not even: slow drifting billows
		if ((i & 3) == 0) {
			w = 0.65 + 0.7 * textureLod(grunge, p.xz * 0.05 + vec2(TIME * 0.004, p.y * 0.07), 2.0).g;
		}
		// (what is right before the lens does not count: it would lie over whoever rides there)
		lit += clamp((m.r / max(m.g, 1e-4) - d) * soft + 0.5, 0.0, 1.0) * m.g * w * smoothstep(1.8, 7.5, t);
		t += st;
	}
	float c = dot(rd, sd);
	float ph = mix(hg(c, aniso), hg(c, -0.2), 0.25);
	vec3 col = sun_col * lit * st * density * ph;
	col += haze * L * haze_density;
	ALBEDO = col;
	ALPHA = 0.0;
}
