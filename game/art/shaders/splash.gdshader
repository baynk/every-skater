shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, skip_vertex_transform;
// Water thrown up: every instance flies by itself from where and when it was thrown, and is gone where it comes down to the water again.
// Transform: x axis = speed, y axis = (size, kind, height of the water), z axis = (length drawn per m/s, drag, how much it spreads), origin = place.
// Kinds: 0 drops, 1 torn sheets, 2 mist. Custom: when, how long, seed, how thick.
#include "res://art/shaders/ambient.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float now = 0.0;
varying vec2 q;
varying flat vec4 life;                // age 0..1, seed, thickness, kind
varying flat vec3 env;
varying vec3 view_pos;
varying float above;

float spot(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float cloud(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(spot(i), spot(i + vec2(1.0, 0.0)), f.x), mix(spot(i + vec2(0.0, 1.0)), spot(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	float t = max(now - INSTANCE_CUSTOM.x, 0.0);
	float a = t / max(INSTANCE_CUSTOM.y, 0.01);
	float size = MODEL_MATRIX[1].x;
	float kind = MODEL_MATRIX[1].y;
	float level = MODEL_MATRIX[1].z;
	float k = max(MODEL_MATRIX[2].y, 0.02);
	vec3 v = MODEL_MATRIX[0].xyz;
	float g = kind > 1.5 ? 0.6 : 9.81;
	float e = exp(-k * t);
	vec3 p = MODEL_MATRIX[3].xyz + v * (1.0 - e) / k;
	p.y -= g * (t - (1.0 - e) / k) / k;
	vec3 vn = v * e;
	vn.y -= g * (1.0 - e) / k;
	size *= 1.0 + MODEL_MATRIX[2].z * t;
	float on = step(INSTANCE_CUSTOM.x, now) * step(a, 1.0) * step(0.001, INSTANCE_CUSTOM.w);
	// drawn out along the way it flies
	vec3 vv = mat3(VIEW_MATRIX) * vn;
	float sp = length(vv.xy);
	vec2 ax = sp > 0.05 ? vv.xy / sp : vec2(0.0, 1.0);
	float r = INSTANCE_CUSTOM.z * 6.283;
	if (kind > 1.5) {
		ax = vec2(cos(r), sin(r));
	}
	if (kind > 0.5 && kind < 1.5) {
		size *= 1.0 - 0.62 * a;             // it gathers into drops
	}
	float len = size * (kind > 0.5 && kind < 1.5 ? 1.6 : 1.0) + sp * MODEL_MATRIX[2].x;
	vec2 c = ax * VERTEX.y * len + vec2(ax.y, -ax.x) * VERTEX.x * size;
	view_pos = (VIEW_MATRIX * vec4(p, 1.0)).xyz + vec3(c, 0.0) * on;
	VERTEX = view_pos;
	above = (INV_VIEW_MATRIX * vec4(view_pos, 1.0)).y - level;
	NORMAL = vec3(0.0, 0.0, 1.0);
	q = UV * 2.0 - 1.0;
	life = vec4(clamp(a, 0.0, 1.0), INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.w * on, kind);
	env = art_ambient(p, vec3(0.0, 1.0, 0.0));
}

void fragment() {
	float r = dot(q, q);
	float body;
	if (life.w < 0.5) {
		body = smoothstep(1.0, 0.25, r);
	} else if (life.w < 1.5) {
		// a sheet tears into strings, the strings into drops
		vec2 u = q * vec2(5.6, 1.5) + vec2(life.y * 71.3, life.y * 31.1);
		float n = cloud(u) * 0.34 + cloud(u * vec2(2.3, 3.4)) * 0.36 + cloud(u * vec2(4.1, 9.3)) * 0.30;
		float tear = 0.40 + 0.40 * life.x;
		body = smoothstep(tear, tear + 0.15, n + 0.12 * (1.0 - r)) * smoothstep(1.0, 0.15, r);
	} else {
		vec2 u = q * 1.4 + vec2(life.y * 17.3, life.y * 53.1);
		float n = cloud(u) * 0.6 + cloud(u * 2.6 + life.x) * 0.4;
		body = pow(max(1.0 - r, 0.0), 1.6) * smoothstep(0.15, 0.9, n + 0.2 * (1.0 - r));
	}
	float fade = smoothstep(0.0, 0.05, life.x) * (life.w > 0.5 ? pow(1.0 - life.x, life.w > 1.5 ? 1.8 : 1.2) : 1.0 - smoothstep(0.75, 1.0, life.x));
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float behind = view_pos.z - w.z / w.w;
	float soft = smoothstep(0.0, life.w > 1.5 ? 0.5 : 0.04, behind) * smoothstep(0.12, 0.5, -view_pos.z) * smoothstep(-0.02, 0.06, above);
	ALPHA = clamp(body * fade * soft * life.z, 0.0, 1.0);
	// river water: grey in the air, a little of its own brown where it is thick
	ALBEDO = life.w > 0.5 && life.w < 1.5 ? vec3(0.47, 0.46, 0.425) : vec3(0.58, 0.575, 0.555);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	IRRADIANCE = vec4(env, 1.0);
}

void light() {
	// water in the air lets light through: brightest towards the sun
	float f = dot(LIGHT, -VIEW);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.20 + 0.85 * pow(max(f, 0.0), 5.0));
}
