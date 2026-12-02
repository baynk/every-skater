shader_type spatial;
render_mode specular_schlick_ggx, shadows_disabled;
// Pavement lights (tools/art/lamps.py: vaults): an iron grating of round glass lenses. COLOR.r 1 seen from below, where day comes through, 0 from above. UV metres.
#include "res://art/shaders/ambient.gdshaderinc"
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 day = vec3(0.80, 0.92, 1.06);
uniform float energy = 0.85;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec2 q = UV / 0.135;
	vec2 id = floor(q), f = (fract(q) - 0.5) * 0.135;
	float aa = fwidth(UV.x) + fwidth(UV.y) + 1e-4;
	float lens = 1.0 - smoothstep(0.050 - aa * 0.5, 0.050 + aa * 0.5, length(f));
	lens = mix(lens, 0.43, smoothstep(0.05, 0.12, aa));
	float bar = min(abs(fract(UV.x / 0.54 + 0.5) - 0.5) * 0.54, abs(fract(UV.y / 0.54 + 0.5) - 0.5) * 0.54);
	lens *= smoothstep(0.012, 0.018, bar);
	float h = fract(sin(dot(id + floor(wpos.xz), vec2(12.9898, 78.233))) * 43758.5453);
	vec4 g = texture(grunge, wpos.xz * 0.55);
	float dirt = 0.45 + 0.65 * g.g;
	float gone = step(0.93, h);
	vec3 iron = vec3(0.040, 0.034, 0.030) * (0.7 + 0.6 * g.a);
	float below = COLOR.r;
	ALBEDO = mix(iron, mix(vec3(0.030, 0.036, 0.036), vec3(0.10, 0.115, 0.115), g.r) * mix(1.0, 0.3, below), lens);
	ROUGHNESS = mix(0.75, 0.16, lens);
	SPECULAR = mix(0.3, 0.6, lens);
	EMISSION = day * energy * lens * below * dirt * mix(mix(0.75, 1.1, h), 1.9, gone) * (0.65 + 0.35 * smoothstep(0.05, 0.0, length(f)));
	vec3 n = normalize(wnrm);
	IRRADIANCE = vec4(art_ambient(wpos + n * 0.1, n), 1.0);
	RADIANCE = art_reflect(wpos + n * 0.1, n, CAMERA_POSITION_WORLD);
}
