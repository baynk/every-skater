shader_type spatial;
render_mode blend_mix, specular_schlick_ggx, depth_draw_never, shadows_disabled;
// A thread of water that runs along a bed of concrete (tools/art/puddles.py: streams). UV.x metres down it, UV.y -1..1 across; COLOR.r how much of it.
#include "res://art/shaders/ambient.gdshaderinc"
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D waves : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 w = wpos.xz;
	float n = texture(grunge, w * 0.21).g * 0.45 + texture(grunge, w * 0.83).r * 0.33 + texture(grunge, w * 2.7).a * 0.22;
	float h = 0.52 - abs(UV.y) * 0.95 + (n - 0.5) * 0.95 - (1.0 - COLOR.r) * 0.8;
	float damp = smoothstep(-0.14, 0.02, h);
	float film = smoothstep(0.02, 0.10, h);
	float t = TIME;
	// it runs quicker in the middle and combs round what stands up
	float v = 0.34 + 0.22 * film;
	vec2 q = vec2(UV.x - t * v, w.y * 1.3);
	vec2 a = texture(waves, q * vec2(0.55, 1.15)).xy * 2.0 - 1.0;
	vec2 b = texture(waves, vec2(UV.x - t * v * 1.5, w.y) * vec2(1.6, 2.6) + 0.37).xy * 2.0 - 1.0;
	vec2 s = (a * 0.6 + b * 0.5) * 0.22 * film;
	float streak = texture(grunge, vec2((UV.x - t * 0.5) * 0.30, w.y * 2.4)).g;
	float foam = smoothstep(0.80, 0.93, streak) * smoothstep(0.10, 0.26, h) * 0.22;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-s.x, 1.0, -s.y)), 0.0)).xyz);
	ALBEDO = mix(vec3(0.030, 0.032, 0.026), vec3(0.52, 0.51, 0.47), foam);
	ROUGHNESS = mix(0.55, 0.05, film) + foam * 0.5;
	SPECULAR = mix(0.25, 0.55, film);
	ALPHA = clamp(damp * 0.42 + film * 0.34 + foam * 0.2, 0.0, 0.92);
	IRRADIANCE = vec4(art_ambient(wpos + vec3(0.0, 0.1, 0.0), vec3(0.0, 1.0, 0.0)), 1.0);
}
