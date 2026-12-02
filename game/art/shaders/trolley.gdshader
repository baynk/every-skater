shader_type spatial;
render_mode specular_schlick_ggx;
// The works' tram on the viaduct (game/src/art/trolley.gd): painted iron and wood, far off. COLOR what it is (alpha: how rough).
#include "res://art/shaders/ambient.gdshaderinc"
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wpos;
varying vec3 own;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = VERTEX;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec4 g = texture(grunge, vec2(own.x + own.z, own.y) * 0.31);
	vec4 r = texture(grunge, vec2(own.x * 0.9 + own.z * 0.7, own.y * 0.16));
	vec3 c = COLOR.rgb * (0.75 + 0.5 * g.g);
	c = mix(c, c * vec3(0.50, 0.44, 0.38), smoothstep(0.45, 0.75, r.b) * 0.6 * step(abs(n.y), 0.5));
	c = mix(c, vec3(0.115, 0.058, 0.034), smoothstep(0.64, 0.74, g.r) * 0.6 * step(0.3, COLOR.a));
	ALBEDO = c;
	ROUGHNESS = clamp(COLOR.a + (g.b - 0.5) * 0.2, 0.06, 1.0);
	SPECULAR = 0.4;
	IRRADIANCE = vec4(art_ambient(wpos, n), 1.0);
	RADIANCE = art_reflect(wpos, n, CAMERA_POSITION_WORLD);
}
