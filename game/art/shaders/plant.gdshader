shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;
// Grass, weeds, ivy, shrubs: cut-out cards and leaves. Instance custom: rgb tone, a wind phase (white when there is none).
#include "res://art/shaders/ambient.gdshaderinc"
#include "res://art/shaders/lens.gdshaderinc"

uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float cut = 0.40;
uniform float through = 0.6;
uniform float sway = 1.0;
uniform float height = 0.4;          // height at which the sway is full
uniform vec3 tint = vec3(1.0);
uniform float sat = 1.0;
uniform bool from_below = true;      // dark at the root
varying vec3 wnrm;
varying vec3 amb;
varying flat vec3 tone;
varying float lev;

void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lev = clamp(VERTEX.y / height, 0.0, 1.0);
	float t = TIME;
	vec3 c = MODEL_MATRIX[3].xyz;
	float ph = dot(c.xz, vec2(1.3, 1.7));
	vec3 w = vec3(sin(t * 1.4 + ph) + 0.4 * sin(t * 3.3 + ph * 2.1 + VERTEX.x * 9.0), 0.0, 0.7 * sin(t * 1.15 + ph * 1.3 + 1.0)) * 0.035 * lev * lev * sway * height;
	o += w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(o, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	amb = art_ambient(o, normalize(wnrm + vec3(0.0, 0.7, 0.0))) * 0.65 + art_ambient(o, -wnrm) * 0.35;
	tone = mix(vec3(1.0), INSTANCE_CUSTOM.rgb * 2.0, step(0.001, INSTANCE_CUSTOM.a));
}

void fragment() {
	vec4 a = texture(tex, UV, art_mip * 0.5);
	ALPHA = a.a * COLOR.a;
	if (!IN_SHADOW_PASS && lens_off(VERTEX, FRAGCOORD.xy, TIME)) {
		ALPHA = 0.0;
	}
	ALPHA_SCISSOR_THRESHOLD = cut;
	vec3 alb = a.rgb * tint * tone * COLOR.rgb;
	alb = mix(vec3(dot(alb, vec3(0.3, 0.6, 0.1))), alb, sat);
	ALBEDO = alb;
	ROUGHNESS = 0.7;
	SPECULAR = 0.22;
	vec3 n = normalize(wnrm);
	if (!FRONT_FACING) {
		n = -n;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	BACKLIGHT = alb * vec3(1.1, 1.0, 0.55) * through;
	float root = from_below ? mix(0.45, 1.0, smoothstep(0.0, 0.6, lev)) : 1.0;
	IRRADIANCE = vec4(amb * root, 1.0);
}
