shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx, world_vertex_coords, skip_vertex_transform;
// Leaves in the air round the camera: a box of them that wraps, kept above the ground and out of rooms by the height map.
#include "res://art/shaders/ambient.gdshaderinc"
uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D height : repeat_disable, filter_nearest;
uniform vec4 hbox = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 wind = vec3(1.25, -0.62, -0.75);
uniform vec3 box = vec3(30.0, 11.0, 30.0);
uniform float cut = 0.45;
varying vec3 wpos;
varying vec3 wnrm;
varying flat vec3 tone;
varying vec2 auv;

vec3 turn(vec3 v, vec3 k, float a) {
	return v * cos(a) + cross(k, v) * sin(a) + k * dot(k, v) * (1.0 - cos(a));
}

void vertex() {
	vec3 cam = CAMERA_POSITION_WORLD;
	vec4 r = INSTANCE_CUSTOM;                       // four random numbers
	float t = TIME;
	t += 2.6 * sin(t * 0.23) + 0.9 * sin(t * 0.61 + 1.0);                // it blows in gusts
	float sp = mix(0.65, 1.25, r.w);
	vec3 p = r.xyz * box + wind * vec3(sp, mix(0.6, 1.3, fract(r.w * 7.3)), sp) * t;
	p += vec3(sin(t * 0.7 + r.x * 40.0), sin(t * 1.1 + r.y * 40.0) * 0.5, cos(t * 0.6 + r.z * 40.0)) * 0.55;
	p = cam + mod(p - cam + box * 0.5, box) - box * 0.5;
	p.y += 1.5;
	vec2 hv = (p.xz - hbox.xy) / hbox.zw;
	float h = textureLod(height, hv, 0.0).r;
	float s = mix(0.055, 0.095, fract(r.w * 13.1));
	s *= step(h + 0.04, p.y) * step(0.0, hv.x) * step(hv.x, 1.0) * step(0.0, hv.y) * step(hv.y, 1.0);
	vec3 q = abs(p - cam) / (box * 0.5);
	s *= smoothstep(1.0, 0.86, max(q.x, q.z)) * smoothstep(1.2, 2.6, length(p - cam));
	vec3 k = normalize(vec3(r.x - 0.5, 0.35, r.z - 0.5));
	float a = t * mix(1.2, 4.2, r.y) + r.z * 40.0;
	vec3 local = (VERTEX - MODEL_MATRIX[3].xyz);
	vec3 v = turn(local * s, k, a);
	v = turn(v, vec3(0.0, 0.0, 1.0), sin(t * 1.9 + r.x * 30.0) * 0.8);
	wpos = p + v;
	wnrm = normalize(turn(turn(NORMAL, k, a), vec3(0.0, 0.0, 1.0), sin(t * 1.9 + r.x * 30.0) * 0.8));
	VERTEX = (VIEW_MATRIX * vec4(wpos, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(wnrm, 0.0)).xyz;
	float c = floor(fract(r.w * 31.7) * 16.0);
	auv = (vec2(mod(c, 4.0), floor(c / 4.0)) + UV) * 0.25;
	tone = vec3(mix(0.8, 1.15, r.y));
}

void fragment() {
	vec4 a = texture(tex, auv);
	ALPHA = a.a;
	ALPHA_SCISSOR_THRESHOLD = cut;
	vec3 alb = a.rgb * tone * 0.85;
	ALBEDO = alb;
	ROUGHNESS = 0.65;
	SPECULAR = 0.3;
	vec3 n = normalize(wnrm);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		n = -n;
	}
	BACKLIGHT = alb * vec3(0.9, 0.75, 0.35);
	IRRADIANCE = vec4(art_ambient(wpos, n) * 0.65 + art_ambient(wpos, -n) * 0.35, 1.0);
}
