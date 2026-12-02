shader_type spatial;
// Climbing plants: single leaves in one mesh. COLOR.rgb tone / 2.5, a phase.
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;
#include "res://art/shaders/ambient.gdshaderinc"
#include "res://art/shaders/lens.gdshaderinc"

uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float cut = 0.42;
varying vec3 wnrm;
varying vec3 amb;

void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;
	float gust = 0.5 + 0.5 * sin(t * 0.7 + o.x * 0.35 + o.z * 0.35 - o.y * 0.2);
	float f = sin(t * (3.0 + COLOR.a * 2.0) + COLOR.a * 40.0 + o.y * 2.0) * (0.35 + gust);
	float tip = step(fract(UV.y * 4.0), 0.5) * 0.35 + step(0.5, fract(UV.y * 4.0));
	o += normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz) * f * 0.006 * tip;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(o, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	amb = (art_ambient(o, normalize(wnrm + vec3(0.0, 0.4, 0.0))) * 0.75 + art_ambient(o, -wnrm) * 0.20) * clamp(dot(COLOR.rgb, vec3(0.8)), 0.35, 1.0);
}

void fragment() {
	vec4 a = texture(tex, UV, art_mip * 0.5);
	ALPHA = a.a;
	if (!IN_SHADOW_PASS && lens_off(VERTEX, FRAGCOORD.xy, TIME)) {
		ALPHA = 0.0;
	}
	ALPHA_SCISSOR_THRESHOLD = cut;
	vec3 alb = a.rgb * COLOR.rgb * 2.5;
	ALBEDO = min(alb, vec3(0.8));
	ROUGHNESS = 0.48;
	SPECULAR = 0.35;
	vec3 n = normalize(wnrm);
	if (!FRONT_FACING) {
		n = -n;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	BACKLIGHT = alb * vec3(0.55, 0.50, 0.30);
	IRRADIANCE = vec4(amb, 1.0);
}
