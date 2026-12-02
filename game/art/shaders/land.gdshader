shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
// Ground outside the walls. COLOR: r wet by the river, g meadow, b under trees.
#include "res://art/shaders/ambient.gdshaderinc"
uniform sampler2D litter_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 litter_tint = vec3(1.0);
uniform vec3 grass_tint = vec3(1.0);
uniform vec3 gravel_tint = vec3(1.0);
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec2 p = wpos.xz;
	vec4 g1 = texture(grunge, p * 0.021);
	vec4 g2 = texture(grunge, p * 0.13 + 0.3);
	vec4 g3 = texture(grunge, p * 0.0041 + 0.6);
	vec3 l = texture(litter_a, p / 2.3).rgb * litter_tint;
	vec3 g = texture(grass_a, p / 3.1).rgb * grass_tint;
	g = mix(g, g * vec3(1.25, 1.02, 0.62), smoothstep(0.35, 0.7, g1.g * 0.6 + g3.g * 0.4));
	vec3 s = texture(gravel_a, p / 2.0).rgb * gravel_tint;
	float m = smoothstep(0.35, 0.65, COLOR.g + (g2.g - 0.5) * 0.7 + (g1.r - 0.5) * 0.5);
	vec3 a = mix(l, g, m);
	a *= 0.75 + 0.5 * g1.g + 0.3 * (g3.r - 0.5);
	a *= mix(vec3(1.0), vec3(0.58, 0.62, 0.50), COLOR.b);              // the floor of a wood: damp, moss, needles
	// where it is steep the rock shows, in a wood only here and there
	float steep = smoothstep(0.80, 0.62, wnrm.y + (g2.g - 0.5) * 0.24 + (g1.b - 0.5) * 0.16);
	steep *= 1.0 - COLOR.b * (1.0 - smoothstep(0.50, 0.64, g1.g * 0.6 + g3.b * 0.4));
	if (steep > 0.0) {
		vec4 rk = texture(grunge, vec2(dot(wpos.xz, vec2(0.7, 0.7)) * 0.06, wpos.y * 0.11));
		vec3 rock = vec3(0.150, 0.138, 0.122) * (0.55 + 0.9 * rk.g) * (0.75 + 0.5 * texture(grunge, vec2(dot(wpos.xz, vec2(0.7, -0.7)), wpos.y) * 0.31).a);
		a = mix(a, rock, steep * 0.9);
	}
	float wet = smoothstep(0.3, 0.8, COLOR.r + (g2.r - 0.5) * 0.5);
	a = mix(a, s * mix(1.0, 0.45, COLOR.r), wet);
	ALBEDO = a;
	ROUGHNESS = mix(0.95, 0.55, wet * COLOR.r);
	SPECULAR = 0.2;
	vec3 n = normalize(wnrm);
	IRRADIANCE = vec4(art_cube_at(n) * mix(1.0, 0.42, COLOR.b * (1.0 - wet)), 1.0);
	AO = mix(1.0, 0.6, COLOR.b);
	AO_LIGHT_AFFECT = 0.75;
}
