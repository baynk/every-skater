shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, skip_vertex_transform;
// Dust off the ground: every instance flies by itself from where and when it was thrown. Transform: x axis = speed, y axis.x = size,
// y axis.y = rise, origin = place. Custom: when, how long, seed, how thick.
#include "res://art/shaders/ambient.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float now = 0.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
varying vec2 q;
varying flat vec4 life;                // age 0..1, seed, thickness, size
varying flat vec3 env;
varying flat vec3 colour;
varying vec3 view_pos;

float spot(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float cloud(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(spot(i), spot(i + vec2(1.0, 0.0)), f.x), mix(spot(i + vec2(0.0, 1.0)), spot(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	float t = now - INSTANCE_CUSTOM.x;
	float a = t / max(INSTANCE_CUSTOM.y, 0.01);
	float size = MODEL_MATRIX[1].x;
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 p = MODEL_MATRIX[3].xyz + v * (1.0 - exp(-t * 4.5)) / 4.5;
	p.y += MODEL_MATRIX[1].y * t;
	vec3 wind = vec3(0.30, 0.0, -0.18);
	p += wind * t * t * 0.35;
	size *= 0.45 + 1.5 * sqrt(max(a, 0.0));
	float on = step(0.0, t) * step(a, 1.0) * step(0.001, INSTANCE_CUSTOM.w);
	float r = INSTANCE_CUSTOM.z * 6.283 + t * (INSTANCE_CUSTOM.z - 0.5);
	vec2 c = mat2(vec2(cos(r), sin(r)), vec2(-sin(r), cos(r))) * VERTEX.xy;
	view_pos = (VIEW_MATRIX * vec4(p, 1.0)).xyz + vec3(c, 0.0) * size * on;
	VERTEX = view_pos;
	NORMAL = vec3(0.0, 0.0, 1.0);
	q = VERTEX.xy * 0.0 + c * 2.0;
	life = vec4(clamp(a, 0.0, 1.0), INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.w * on, size);
	colour = COLOR.rgb;
	env = art_ambient(p, vec3(0.0, 1.0, 0.0)) * 0.6 + art_ambient(p, normalize(vec3(0.0, -0.2, 0.0) - sun_dir * 0.5)) * 0.4;
}

void fragment() {
	float r = dot(q, q);
	vec2 u = q * 1.3 + vec2(life.y * 71.3, life.y * 31.1);
	float n = cloud(u) * 0.55 + cloud(u * 2.3 + life.x * 0.5) * 0.29 + cloud(u * 5.1 - life.x * 0.8) * 0.16;
	float body = pow(max(1.0 - r, 0.0), 1.5) * smoothstep(0.12 + 0.22 * life.x, 0.92, n + 0.22 * (1.0 - r));
	float fade = smoothstep(0.0, 0.06, life.x) * pow(1.0 - life.x, 1.6);
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float behind = view_pos.z - w.z / w.w;
	float soft = smoothstep(0.0, 0.45, behind) * smoothstep(0.15, 0.6, -view_pos.z);
	ALPHA = clamp(body * fade * soft * life.z, 0.0, 1.0);
	ALBEDO = colour;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	IRRADIANCE = vec4(env, 1.0);
}

void light() {
	// lit from any side, most when looking towards the sun
	float f = dot(LIGHT, -VIEW);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.22 + 0.75 * pow(max(f, 0.0), 6.0)) * 1.0;
}
