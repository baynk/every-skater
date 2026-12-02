shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// Other people (game/src/art/people.gd): each bone's matrices at a fifteenth of a second are a row of a picture; no skeleton.
// CUSTOM0 its four bones / 255, CUSTOM1 how much of each, COLOR.r how much of it is head.
#include "res://art/shaders/ambient.gdshaderinc"
#include "res://art/shaders/people.gdshaderinc"

void fragment() {
	vec3 a = texture(colour, UV, art_mip).rgb;
	vec3 t = texture(bumps, UV, art_mip).rgb * 2.0 - 1.0;
	vec3 n = normalize(wtan * t.x * 0.9 + wbin * t.y * 0.9 + wnrm * max(t.z, 0.3));
	ALBEDO = a * (0.80 + 0.20 * clamp(t.z, 0.0, 1.0));
	bool skin = a.r > a.g * 1.22 && a.g > a.b * 1.05 && UV.y > 0.66;
	ROUGHNESS = skin ? 0.55 : 0.88;
	SPECULAR = skin ? 0.35 : 0.22;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	IRRADIANCE = vec4(art_ambient(wpos + vec3(0.0, 0.1, 0.0), n), 1.0);
	RADIANCE = art_reflect(wpos, n, CAMERA_POSITION_WORLD);
}
