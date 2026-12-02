shader_type spatial;
// Iron covers and gratings let into floors: the floor's own baked light through UV2.
render_mode cull_back;
#include "res://art/shaders/ambient.gdshaderinc"
uniform sampler2D tex_a : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_n : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray lightmap : filter_linear, repeat_disable;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 a = texture(tex_a, UV, art_mip);
	vec4 n = texture(tex_n, UV, art_mip);
	vec4 g = texture(grunge, wpos.xz * 0.9);
	vec2 xy = n.xy * 2.0 - 1.0;
	vec3 gw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	NORMAL = normalize(TANGENT * xy.x + BINORMAL * xy.y + NORMAL * sqrt(max(1.0 - dot(xy, xy), 0.05)));
	float d = 0.30 * g.r;
	ALBEDO = mix(a.rgb * (0.85 + 0.3 * g.g), vec3(0.20, 0.18, 0.15), d);
	ALPHA = a.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = clamp(n.z + d * 0.3, 0.15, 1.0);
	METALLIC = n.w * (1.0 - d);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (UV2.x >= 0.0) {
		IRRADIANCE = vec4(textureLod(lightmap, vec3(fract(UV2.x), UV2.y, floor(UV2.x)), 0.0).rgb * clamp(art_vol_on ? art_relief(art_lum(wpos), gw, nw) : 1.0, 0.4, 1.7), 1.0);
	} else {
		IRRADIANCE = vec4(art_ambient(wpos, nw), 1.0);
	}
}
