shader_type spatial;
render_mode diffuse_lambert, specular_disabled, shadows_disabled, cull_disabled;
// Wooded ridges that close the view (tools/art/land.py: ridges). COLOR: r which of them (0 near, 1 far), g firs, b the crest.
#include "res://art/shaders/ambient.gdshaderinc"
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_col = vec3(1.0);
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec2 p = vec2(atan(wpos.x, wpos.z) * 500.0, wpos.y * 1.4);
	// (no pattern that comes again after a few trees: from here it would be a weave)
	vec2 p2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	vec4 g1 = texture(grunge, p * 0.0031);
	vec4 g2 = texture(grunge, p2 * 0.0107 + 0.3) * 0.6 + texture(grunge, p * 0.0173 + 0.11) * 0.4;
	vec4 g3 = mix(texture(grunge, p2 * 0.037 + 0.7), texture(grunge, p * 0.0231 + 0.43), 0.5);
	float fir = smoothstep(0.42, 0.60, COLOR.g * 0.6 + g1.g * 0.5 + (g2.r - 0.5) * 0.5);
	vec3 gold = mix(vec3(0.150, 0.078, 0.022), vec3(0.105, 0.042, 0.018), smoothstep(0.4, 0.65, g2.g));
	gold = mix(gold, vec3(0.062, 0.050, 0.036), smoothstep(0.55, 0.75, g1.b));
	vec3 a = mix(gold, vec3(0.016, 0.024, 0.014), fir);
	a *= 0.55 + 0.9 * g3.g;
	ALBEDO = a;
	ROUGHNESS = 1.0;
	vec3 n = normalize(wnrm + vec3(g3.r - 0.5, g3.a - 0.5, g3.g - 0.5) * 0.9);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	IRRADIANCE = vec4(art_cube_at(n) * 0.7, 1.0);
	// the air before it: warm and bright towards the sun, blue away from it, thicker in the valley
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float c = max(dot(v, sun_dir), 0.0);
	vec3 air = mix(vec3(0.40, 0.47, 0.58), vec3(0.95, 0.80, 0.60), pow(c, 2.0) * 0.85 + 0.10) * (0.62 + 0.75 * pow(c, 5.0));
	float thick = mix(0.50, 0.82, COLOR.r) + 0.14 * smoothstep(70.0, 0.0, wpos.y);
	FOG = vec4(air, clamp(thick, 0.0, 0.94));
}
