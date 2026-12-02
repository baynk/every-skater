shader_type spatial;
render_mode specular_schlick_ggx;
// Things that move: their own textures, the baked light of the place round them.
#include "res://art/shaders/ambient.gdshaderinc"

uniform sampler2D tex_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D tex_n : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;
uniform sampler2D tex_orm : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform float n_amount = 1.0;
uniform float rough = 1.0;
uniform float metal = 0.0;
uniform float spec = 0.5;
uniform bool use_orm = false;
uniform bool baked = false;
// the lining of a shoe (1 - COLOR.a: where) is drawn as if it were this much further off, in metres: the sock is in front of it
uniform float lining = 0.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 c = PROJECTION_MATRIX * v;
	if (lining > 0.0 && !IN_SHADOW_PASS) {
		vec4 e = PROJECTION_MATRIX * vec4(v.xyz + normalize(v.xyz) * (lining * (1.0 - COLOR.a)), 1.0);
		c.z = e.z / e.w * c.w;
	}
	POSITION = c;
}

void fragment() {
	vec4 a = texture(tex_a, UV) * tint;
	ALBEDO = a.rgb * COLOR.rgb;
	vec3 nt = texture(tex_n, UV).xyz;
	nt.xy = (nt.xy * 2.0 - 1.0) * n_amount;
	nt.z = sqrt(max(1.0 - dot(nt.xy, nt.xy), 0.05));
	vec3 nv = normalize(TANGENT * nt.x + BINORMAL * nt.y + NORMAL * nt.z);
	NORMAL = nv;
	if (use_orm) {
		vec3 o = texture(tex_orm, UV).rgb;
		AO = o.r;
		AO_LIGHT_AFFECT = 0.15;
		ROUGHNESS = clamp(o.g * rough, 0.05, 1.0);
		METALLIC = o.b * metal;
	} else {
		ROUGHNESS = rough;
		METALLIC = metal;
	}
	SPECULAR = spec;
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(nv, 0.0)).xyz);
	IRRADIANCE = vec4(baked ? art_ambient(wpos, nw) : vec3(0.0), baked ? 1.0 : 0.0);
	RADIANCE = art_reflect(wpos, nw, CAMERA_POSITION_WORLD);
}
