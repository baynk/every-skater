shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx;
// Tree crowns, shrubs, ivy: cards. COLOR.rgb linear leaf colour, COLOR.a openness to the sky.
#include "res://art/shaders/ambient.gdshaderinc"
#include "res://art/shaders/lens.gdshaderinc"
#include "res://art/shaders/tree.gdshaderinc"

uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap;
uniform float cut = 0.42;
uniform float through = 0.75;
uniform float sway = 1.0;
uniform float flutter = 1.0;
uniform float sky_gain = 1.0;
uniform vec3 tint = vec3(2.0);
uniform float turned = 0.0;            // 1: every tree in its own colour of the year
uniform float lean = 1.0;
uniform float inner = 0.35;            // leaves deep in the crown: how much of the light
uniform float open_to = 0.45;          // openness from which a leaf counts as an outer one
uniform float inner_sun = 0.8;         // ... and of the sun
varying vec3 wnrm;
varying vec3 amb;
varying flat vec3 year;

void vertex() {
	year = turned > 0.0 ? mix(vec3(1.0), tree_turned(MODEL_MATRIX[3].xz), turned) : vec3(1.0);
	vec3 o = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float lev = clamp(VERTEX.y * 0.08, 0.0, 1.2);
	float t = TIME;
	float ph = dot(o.xz, vec2(0.13, 0.17));
	vec3 w = vec3(sin(t * 0.9 + ph) + 0.5 * sin(t * 1.7 + ph * 2.3), 0.0, 0.7 * sin(t * 0.77 + ph * 1.3 + 1.0)) * 0.018 * lev * sway;
	float f = sin(t * 5.1 + dot(o, vec3(5.1, 3.7, 4.3))) * sin(t * 2.3 + dot(o, vec3(1.1, 2.7, 1.9)));
	w += NORMAL * f * 0.010 * flutter;
	o += w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(o, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	amb = (art_ambient(o, wnrm) * 0.6 + art_ambient(o, -wnrm) * 0.4) * mix(0.30, 1.15, COLOR.a) * sky_gain;
}

void fragment() {
	vec4 a = texture(tex, UV, art_mip * 0.5);
	// a card seen from its edge is a smear: it goes
	vec3 flat_n = cross(dFdx(VERTEX), dFdy(VERTEX));
	float face = IN_SHADOW_PASS ? 1.0 : abs(dot(flat_n, VERTEX)) / max(length(flat_n) * length(VERTEX), 1e-9);
	ALPHA = a.a * smoothstep(0.03, 0.20, face);
	if (!IN_SHADOW_PASS && lens_off(VERTEX, FRAGCOORD.xy, TIME)) {
		ALPHA = 0.0;
	}
	ALPHA_SCISSOR_THRESHOLD = cut;
	vec3 alb = a.rgb * tint * COLOR.rgb * year;
	ALBEDO = alb;
	ROUGHNESS = 0.62;
	SPECULAR = 0.25;
	// no two leaves of a clump hang the same way: each has a tint of its own in the sheet, and it leans by that
	float q = clamp(a.r / max(a.g, 0.02) - 1.0, -0.6, 0.6), y = a.g - 0.45;
	vec3 n = normalize(wnrm + lean * (vec3(0.8, 0.3, -0.7) * q + vec3(0.5, -0.8, 0.6) * y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// light comes through a leaf yellower than it bounces off
	BACKLIGHT = alb * vec3(1.15, 1.0, 0.55) * through;
	IRRADIANCE = vec4(amb, 1.0);
	AO = mix(inner, 1.0, smoothstep(0.02, open_to, COLOR.a));
	AO_LIGHT_AFFECT = inner_sun;
}
