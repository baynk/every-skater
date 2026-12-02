shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords;
// Mist at the foot of the dams: soft cards that turn to the camera. VERTEX: the card's middle; UV: its corner (-1..1); COLOR: r half its size / 40 m,
// g its own time, b how thick.
#include "res://art/shaders/ambient.gdshaderinc"
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_col = vec3(1.0);
uniform float amount = 1.0;
varying vec3 wpos;
varying flat vec3 who;

void vertex() {
	vec3 c = VERTEX;
	vec3 to = CAMERA_POSITION_WORLD - c;
	to.y = 0.0;
	to = normalize(to + vec3(1e-4, 0.0, 0.0));
	float s = COLOR.r * 40.0;
	vec3 right = vec3(to.z, 0.0, -to.x);
	c += right * sin(TIME * 0.05 + COLOR.g * 40.0) * s * 0.06;
	VERTEX = c + right * UV.x * s + vec3(0.0, UV.y * s * 0.8, 0.0);
	wpos = VERTEX;
	who = COLOR.rgb;
}

void fragment() {
	vec2 p = UV;
	float t = TIME;
	float n1 = texture(grunge, p * 0.11 + vec2(who.g * 7.0, who.g * 3.0 + t * 0.010)).g;
	float n2 = texture(grunge, p * 0.31 + vec2(who.g * 5.0 + t * 0.006, t * 0.027)).g;
	float d = length(p * vec2(1.0, 1.0) + vec2(0.0, 0.15));
	float a = smoothstep(1.0, 0.15, d + (n1 - 0.5) * 0.9 + (n2 - 0.5) * 0.35);
	a *= smoothstep(-1.0, -0.55, p.y);
	ALPHA = clamp(a * who.b * amount, 0.0, 0.85);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float c = dot(v, sun_dir);
	// light comes through it towards one who looks into the sun; seen with the sun in the back it is white
	float ph = 0.30 + 0.45 * pow(max(c, 0.0), 4.0) + 0.16 * max(-c, 0.0);
	ALBEDO = (sun_col * ph * mix(0.75, 1.15, n2) + art_cube_at(vec3(0.0, 1.0, 0.0)) * 0.75) * 0.9;
}
