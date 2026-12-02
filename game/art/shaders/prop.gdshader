shader_type spatial;
render_mode specular_schlick_ggx;
// Placed objects with their own unwrapped textures: tex_a colour + cavity, tex_n normal xy, roughness, metalness.
#include "res://art/shaders/ambient.gdshaderinc"

uniform sampler2D tex_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(1.0);
uniform float dust = 0.35;
uniform float rough_add = 0.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 a = texture(tex_a, UV, art_mip);
	vec4 n = texture(tex_n, UV, art_mip);
	vec2 xy = n.xy * 2.0 - 1.0;
	vec3 nt = vec3(xy, sqrt(max(1.0 - dot(xy, xy), 0.05)));
	vec3 nv = normalize(TANGENT * nt.x + BINORMAL * nt.y + NORMAL * nt.z);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(nv, 0.0)).xyz);
	vec3 gw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	NORMAL = nv;
	vec4 g = texture(grunge, wpos.xz * 0.7 + wpos.y * 0.31);
	float d = dust * smoothstep(0.2, 0.95, gw.y) * (0.4 + 0.8 * g.r);
	vec3 alb = a.rgb * tint * (1.0 + (g.g - 0.5) * 0.25);
	alb = mix(alb, vec3(0.21, 0.185, 0.15), d);
	alb *= mix(0.72, 1.0, smoothstep(0.1, 0.7, g.r + 0.35 * gw.y + 0.3));
	ALBEDO = alb;
	ROUGHNESS = clamp(n.z + rough_add + d * 0.4, 0.08, 1.0);
	METALLIC = n.w * (1.0 - d);
	SPECULAR = 0.45;
	AO = a.a;
	AO_LIGHT_AFFECT = 0.2;
	IRRADIANCE = vec4(art_ambient(wpos, nw), 1.0);
	RADIANCE = art_reflect(wpos, nw, CAMERA_POSITION_WORLD);
}
