shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;
// Water over the weir. UV: x along it, y down the fall (metres). COLOR: r white water, g how far it has fallen.
#include "res://art/shaders/ambient.gdshaderinc"
uniform sampler2D waves : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float t = TIME;
	float v = UV.y;
	vec4 g = texture(grunge, vec2(UV.x * 0.16, v * 0.07 - t * 0.22));
	vec4 h = texture(grunge, vec2(UV.x * 0.61 + 0.3, v * 0.17 - t * 0.55));
	vec4 k = texture(grunge, vec2(UV.x * 1.7, v * 0.6 - t * 1.1));
	float n = g.g * 0.40 + h.g * 0.35 + k.a * 0.35;
	float foam = smoothstep(0.80 - 0.75 * COLOR.r, 1.05 - 0.70 * COLOR.r, n);
	vec2 s = (texture(waves, vec2(UV.x * 0.22, v * 0.12 - t * 0.35)).xy * 2.0 - 1.0) * 0.5 + (texture(waves, vec2(UV.x * 0.7, v * 0.3 - t * 0.8)).xy * 2.0 - 1.0) * 0.35;
	vec3 nw = normalize(wnrm + vec3(s.y, 0.0, s.x) * 0.5);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	vec3 thin = mix(vec3(0.020, 0.026, 0.018), vec3(0.075, 0.080, 0.055), COLOR.g);
	ALBEDO = mix(thin, vec3(0.74, 0.72, 0.68), foam);
	BACKLIGHT = vec3(0.35, 0.35, 0.30) * foam;
	ROUGHNESS = mix(0.07, 0.85, foam);
	SPECULAR = mix(0.3, 0.2, foam);
	IRRADIANCE = vec4(art_cube_at(nw), 1.0);
	// the spread-out foam ends in shreds
	ALPHA = clamp(COLOR.r * 4.0, 0.0, 1.0) > 0.98 ? 1.0 : clamp(foam * 1.6 + step(UV.y, 6.0), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
