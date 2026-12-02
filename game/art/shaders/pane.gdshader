shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;
// Old window glass: dust and rain streaks, lit through from behind. COLOR: r dirt, g pane random, b broken edge, a whole.
#include "res://art/shaders/ambient.gdshaderinc"

uniform sampler2D grunge : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV + floor(COLOR.g * vec2(31.0, 57.0)) * 0.41;
	float st = texture(grunge, vec2(uv.x * 0.6, uv.y * 0.22)).b;
	float cl = texture(grunge, uv * 0.35).r;
	float dirt = clamp(0.16 + COLOR.r * 0.42 + (st - 0.4) * 0.35 + (cl - 0.5) * 0.45, 0.06, 0.92);
	vec3 n = NORMAL;
	if (!FRONT_FACING) {
		n = -n;
	}
	// panes never sit quite flat
	vec2 tilt = (vec2(fract(COLOR.g * 17.3), fract(COLOR.g * 91.7)) - 0.5) * 0.05 + (texture(grunge, uv * 0.8).rg - 0.5) * 0.03;
	n = normalize(n + (VIEW_MATRIX * vec4(tilt.x, tilt.y, -tilt.x, 0.0)).xyz);
	NORMAL = n;
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = mix(vec3(0.20, 0.21, 0.20), vec3(0.28, 0.25, 0.20), cl);
	ROUGHNESS = mix(0.07, 0.6, dirt);
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ALPHA = mix(0.22, 0.95, dirt);
	BACKLIGHT = vec3(0.55, 0.5, 0.4) * dirt;
	IRRADIANCE = vec4(art_ambient(wpos, nw) + 0.6 * art_ambient(wpos - nw * 0.6, -nw), 1.0);
	EMISSION = vec3(0.0);
}
