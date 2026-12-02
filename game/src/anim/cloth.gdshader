shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;
// Clothes: both sides, a little fuzz at grazing angles, some light through thin cloth.
#include "res://art/shaders/ambient.gdshaderinc"

uniform sampler2D tex_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D tex_n : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;
uniform sampler2D tex_orm : repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform float n_amount = 1.0;
uniform float rough = 1.0;
uniform float fuzz = 0.25;
uniform float through = 0.0;
// how much of the light that is around comes to its inner side
uniform float within = 0.35;
// a fold that was there when the hollows were baked may not be there now: no hollow is darker than this
uniform float hollow = 0.0;
uniform bool baked = false;
// what lies over what: the side that faces the camera is drawn as if it were this much nearer (metres), so that the layer
// beneath does not show through where it stands out by less than that. Nothing moves on the screen, and shadows know nothing of it.
uniform float lift = 0.0;
// and so much more from the shin down, over the shoes
uniform float lift_low = 0.0;
// the side of it that is seen from within is drawn this much further off: what lies against it there is in front of it
uniform float inside = 0.0;
// moving cloth (cloth_sim.gd): where every vertex is, in the order of VERTEX_ID; -1: none, the mesh as it is. The fourth number: which way
// the binormal goes, and 1 + how much nearer the camera (or further from it) it is drawn
uniform int sim_base = -1;
uniform int sim_rows = 0;
uniform sampler2D sim_pos : filter_nearest, repeat_disable;
uniform sampler2D sim_nrm : filter_nearest, repeat_disable;
varying vec3 wpos;

vec3 unoct(vec2 e) {
	vec3 v = vec3(e, 1.0 - abs(e.x) - abs(e.y));
	float t = max(-v.z, 0.0);
	v.x += v.x >= 0.0 ? -t : t;
	v.y += v.y >= 0.0 ? -t : t;
	return normalize(v);
}

void vertex() {
	float up = lift + lift_low * smoothstep(0.34, 0.18, VERTEX.y), far = 0.0;
	if (sim_base >= 0) {
		// this frame and the one before are both there; the engine also draws the one before, for motion vectors
		vec4 now = texelFetch(sim_pos, ivec2(0, 0), 0);
		vec3 was = texelFetch(sim_pos, ivec2(1, 0), 0).xyz;
		bool old = distance(MODEL_MATRIX[3].xyz, was) < distance(MODEL_MATRIX[3].xyz, now.xyz);
		int h = old ? 1 - int(now.w) : int(now.w);
		int k = sim_base + VERTEX_ID;
		ivec2 at = ivec2(k % 128, 1 + h * sim_rows + k / 128);
		vec4 p = texelFetch(sim_pos, at, 0);
		vec4 q = texelFetch(sim_nrm, at, 0);
		VERTEX = p.xyz + vec3(TIME * 0.0);        // TIME makes the engine draw motion vectors for it always
		NORMAL = unoct(q.xy);
		TANGENT = unoct(q.zw);
		BINORMAL = cross(NORMAL, TANGENT) * sign(p.w);
		float more = abs(p.w) - 1.0;
		up += max(more, 0.0);
		far = min(more, 0.0);
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 c = PROJECTION_MATRIX * v;
	if (up + inside - far > 0.0 && !IN_SHADOW_PASS) {
		vec3 d = -normalize(v.xyz);
		float f = dot(normalize(MODELVIEW_NORMAL_MATRIX * NORMAL), d);
		vec4 e = PROJECTION_MATRIX * vec4(v.xyz + d * (far - inside * smoothstep(0.10, 0.45, -f) + up * smoothstep(0.02, 0.35, f)), 1.0);
		c.z = e.z / e.w * c.w;
	}
	POSITION = c;
}

void fragment() {
	vec3 a = texture(tex_a, UV).rgb * tint.rgb;
	ALBEDO = a;
	vec3 nt = texture(tex_n, UV).xyz;
	nt.xy = (nt.xy * 2.0 - 1.0) * n_amount;
	nt.z = sqrt(max(1.0 - dot(nt.xy, nt.xy), 0.05));
	vec3 nv = normalize(TANGENT * nt.x + BINORMAL * nt.y + NORMAL * nt.z);
	NORMAL = nv;
	vec3 o = texture(tex_orm, UV).rgb;
	AO = FRONT_FACING ? max(o.r, hollow) : within;
	AO_LIGHT_AFFECT = FRONT_FACING ? 0.15 : 0.95 - within;
	ROUGHNESS = clamp(o.g * rough, 0.25, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.35;
	BACKLIGHT = a * through;
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(nv, 0.0)).xyz);
	// the fuzz takes the light that is there (RIM would shine in the shade too)
	float graze = pow(1.0 - clamp(dot(nv, VIEW), 0.0, 1.0), 2.0);
	IRRADIANCE = vec4(baked ? art_ambient(wpos, nw) * (1.0 + 1.5 * fuzz * graze) : vec3(0.0), baked ? 1.0 : 0.0);
	RADIANCE = art_reflect(wpos, nw, CAMERA_POSITION_WORLD);
}
