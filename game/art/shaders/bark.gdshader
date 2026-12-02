shader_type spatial;
render_mode specular_schlick_ggx;
// Trunks and boughs.
#include "res://art/shaders/ambient.gdshaderinc"

uniform sampler2D tex_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(1.0);
uniform float sway = 1.0;
varying vec3 wpos;

void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float lev = clamp(VERTEX.y * 0.08, 0.0, 1.2);
	float t = TIME;
	float ph = dot(o.xz, vec2(0.13, 0.17));
	o += vec3(sin(t * 0.9 + ph) + 0.5 * sin(t * 1.7 + ph * 2.3), 0.0, 0.7 * sin(t * 0.77 + ph * 1.3 + 1.0)) * 0.018 * lev * sway * smoothstep(1.5, 5.0, VERTEX.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(o, 1.0)).xyz;
	wpos = o;
}

void fragment() {
	vec4 a = texture(tex_a, UV, art_mip);
	vec4 n = texture(tex_n, UV, art_mip);
	// algae on the side the weather comes from
	vec3 g = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 alb = a.rgb * tint;
	alb = mix(alb, alb * vec3(0.75, 0.95, 0.55), 0.5 * smoothstep(0.0, 0.9, dot(g, normalize(vec3(-0.6, 0.2, -0.6)))));
	ALBEDO = alb * mix(0.75, 1.0, COLOR.a);
	NORMAL_MAP = vec3(n.xy, 1.0);
	NORMAL_MAP_DEPTH = 1.2;
	ROUGHNESS = n.z;
	SPECULAR = 0.3;
	IRRADIANCE = vec4(art_ambient(wpos, g) * COLOR.a, 1.0);
	AO = n.w;
	AO_LIGHT_AFFECT = 0.3;
}
