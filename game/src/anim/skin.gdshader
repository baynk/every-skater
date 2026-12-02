shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
// Skin: a soft edge between light and shade, a warm one, and the baked light of the place.
#include "res://art/shaders/ambient.gdshaderinc"

uniform sampler2D tex_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D tex_n : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;
uniform sampler2D tex_orm : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform float n_amount = 1.0;
uniform float rough = 1.0;
uniform bool baked = false;
// skin under clothes (COLOR.r: how much of this) is drawn as if it were this much further off, in metres, and forearms (COLOR.b) as if they
// were so much nearer; shadows know nothing of it
uniform float sink = 0.0;
uniform float fore = 0.0;
// a shirt under the shirt (COLOR.g: where): its colour, and whether there is one
uniform vec4 under : source_color = vec4(0.0);
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 c = PROJECTION_MATRIX * v;
	if (sink > 0.0 && !IN_SHADOW_PASS) {
		vec3 d = normalize(v.xyz);
		float near = fore * COLOR.b * smoothstep(0.02, 0.35, -dot(normalize(MODELVIEW_NORMAL_MATRIX * NORMAL), d));
		vec4 e = PROJECTION_MATRIX * vec4(v.xyz + d * (sink * COLOR.r - near), 1.0);
		c.z = e.z / e.w * c.w;
	}
	POSITION = c;
}

void fragment() {
	float u = step(0.5, under.a * COLOR.g);
	vec3 a = mix(texture(tex_a, UV).rgb * tint.rgb, under.rgb, u);
	ALBEDO = a;
	vec3 nt = texture(tex_n, UV).xyz;
	nt.xy = (nt.xy * 2.0 - 1.0) * (n_amount * (1.0 - u));
	nt.z = sqrt(max(1.0 - dot(nt.xy, nt.xy), 0.05));
	vec3 nv = normalize(TANGENT * nt.x + BINORMAL * nt.y + NORMAL * nt.z);
	NORMAL = nv;
	vec3 o = texture(tex_orm, UV).rgb;
	AO = o.r;
	AO_LIGHT_AFFECT = 0.2;
	ROUGHNESS = mix(clamp(o.g * rough, 0.22, 1.0), 0.95, u);
	METALLIC = 0.0;
	SPECULAR = mix(0.42, 0.3, u);
	BACKLIGHT = a * vec3(0.06, 0.022, 0.015) * (1.0 - u);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(nv, 0.0)).xyz);
	IRRADIANCE = vec4(baked ? art_ambient(wpos, nw) : vec3(0.0), baked ? 1.0 : 0.0);
	RADIANCE = art_reflect(wpos, nw, CAMERA_POSITION_WORLD);
}
