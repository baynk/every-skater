shader_type spatial;
// Words painted on brickwork long ago. UV the words, UV2 the wall's own texture coordinates in metres, so joints and bumps show through.
render_mode blend_mix, cull_back, depth_draw_never;
#include "res://art/shaders/ambient.gdshaderinc"
uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D wall_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wall_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float tile = 2.0;
uniform float cover = 0.85;
uniform vec3 course = vec3(0.0);       // as on the wall below (world.gdshaderinc)
varying vec3 wpos;

float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(tex, UV, art_mip);
	vec2 w = UV2 / tile;
	vec2 wx = dFdx(w), wy = dFdy(w);
	if (course.x > 0.0) {
		w.x += floor(hash12(vec2(floor(w.y * course.x - course.y), 3.1)) * course.z) / course.z;
	}
	vec4 a = textureGrad(wall_a, w, wx, wy);
	vec4 n = textureGrad(wall_n, w, wx, wy);
	float tone = dot(a.rgb, vec3(0.3, 0.6, 0.1)) / 0.12;
	float joint = smoothstep(0.18, 0.42, a.a);
	float g = texture(grunge, UV2 * 0.8).g;
	ALBEDO = t.rgb * mix(0.80, 1.05, clamp(tone * 0.5, 0.0, 1.0));
	ALPHA = t.a * cover * mix(0.35, 1.0, joint) * mix(0.75, 1.0, g);
	vec2 xy = n.xy * 2.0 - 1.0;
	NORMAL = normalize(TANGENT * xy.x + BINORMAL * xy.y + NORMAL * 1.0);
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	IRRADIANCE = vec4(art_ambient(wpos, nw), 1.0);
}
