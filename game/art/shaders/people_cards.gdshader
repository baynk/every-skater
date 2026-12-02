shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Hair that is drawn on cards (people.gdshader)
#include "res://art/shaders/ambient.gdshaderinc"
#include "res://art/shaders/people.gdshaderinc"

void fragment() {
	vec4 a = texture(colour, UV, art_mip);
	ALPHA = a.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	vec3 n = normalize(wnrm);
	n = FRONT_FACING ? n : -n;
	ALBEDO = a.rgb;
	ROUGHNESS = 0.7;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	IRRADIANCE = vec4(art_ambient(wpos + vec3(0.0, 0.1, 0.0), n), 1.0);
}
