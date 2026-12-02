shader_type spatial;
render_mode cull_back, depth_draw_opaque, specular_schlick_ggx;
// Banks of fallen leaves at the feet of walls (tools/art/drifts.py). COLOR.r how thick there, .b which leaves, .a light of the corner. UV plan metres.
#include "res://art/shaders/ambient.gdshaderinc"
uniform sampler2D tex_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;      // colour, height
uniform sampler2D tex_n : repeat_enable, filter_linear_mipmap_anisotropic;                     // normal xy, roughness, hollows
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float tile = 1.6;
uniform vec3 tint_a : source_color = vec3(0.5);
uniform vec3 tint_b : source_color = vec3(0.5);
uniform vec3 mean = vec3(0.1);
varying vec3 wpos;
varying vec3 wnrm;
varying vec3 amb;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	amb = art_ambient(wpos + vec3(0.0, 0.15, 0.0), wnrm);
}

void fragment() {
	vec2 u = UV / tile;
	vec4 a = texture(tex_a, u, art_mip);
	vec4 n = texture(tex_n, u, art_mip);
	float g = texture(grunge, UV * 0.6).g;
	// thinner outwards: the lowest leaves go first, until only single ones lie there
	float t = clamp(COLOR.r * 1.5 + (g - 0.5) * 0.5, 0.0, 1.0);
	ALPHA = clamp(a.a - (1.02 - 1.15 * t) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 c = a.rgb / mean;
	vec3 k = mix(tint_a, tint_b, smoothstep(0.35, 0.65, COLOR.b + (g - 0.5) * 0.7));
	ALBEDO = clamp(k * mix(vec3(1.0), c, 0.85), vec3(0.0), vec3(0.8));
	vec2 nx = (n.xy * 2.0 - 1.0) * 1.2;
	vec3 w = normalize(wnrm + vec3(nx.x, 0.0, nx.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.0)).xyz);
	ROUGHNESS = clamp(n.b * 0.5 + 0.45, 0.0, 1.0);
	SPECULAR = 0.25;
	IRRADIANCE = vec4(amb * COLOR.a, 1.0);
	AO = mix(0.45, 1.0, n.a) * mix(0.7, 1.0, smoothstep(0.1, 0.6, a.a));
	AO_LIGHT_AFFECT = 0.35;
}
