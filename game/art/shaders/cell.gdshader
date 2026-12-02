shader_type spatial;
render_mode specular_schlick_ggx;
// The rectifier's cell and what stands in it (game/src/art/rectifier.gd). UV2.x what a part is made of.
#include "res://art/shaders/ambient.gdshaderinc"
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap;
uniform vec3 lo;
uniform vec3 hi;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 n = normalize(wnrm);
	int m = int(UV2.x + 0.5);
	vec4 g = texture(grunge, UV * 0.9 + 0.31);
	vec4 h = texture(grunge, UV * 5.3 + 0.7);
	vec3 c = vec3(0.1);
	float rough = 0.6;
	float metal = 0.0;
	float spec = 0.4;
	if (m == 0) {
		// glazed tiles, fifteen by seven and a half, the grout grey
		vec2 q = UV / vec2(0.152, 0.076);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 id = floor(q);
		vec2 f = abs(fract(q) - 0.5);
		vec2 fw = fwidth(q);
		float grout = max(smoothstep(0.5 - 0.016 - fw.x, 0.5 - 0.012, f.x), smoothstep(0.5 - 0.032 - fw.y, 0.5 - 0.024, f.y));
		float r = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
		c = vec3(0.44, 0.415, 0.345) * (0.86 + 0.20 * r) * (r > 0.965 ? 0.6 : 1.0);
		c *= mix(vec3(1.0), vec3(0.62, 0.55, 0.45), smoothstep(0.45, 0.9, g.g) * 0.5 + 0.35 * (1.0 - smoothstep(lo.y, lo.y + 0.35, wpos.y)));
		c = mix(c, vec3(0.16, 0.15, 0.135), grout * 0.85);
		rough = mix(0.16 + 0.25 * g.r, 0.85, grout);
		spec = 0.5;
	} else if (m == 1) {
		c = mix(vec3(0.030, 0.031, 0.032), vec3(0.085, 0.045, 0.026), smoothstep(0.52, 0.85, g.g * 0.6 + h.r * 0.4));
		rough = 0.55 + 0.25 * h.g;
	} else if (m == 2) {
		c = vec3(0.070, 0.030, 0.016) * (0.8 + 0.4 * h.r);
		rough = 0.16;
		spec = 0.6;
	} else if (m == 3) {
		c = vec3(0.030, 0.032, 0.035) * (0.8 + 0.5 * g.r);
		rough = 0.35;
	} else if (m == 4) {
		c = mix(vec3(0.46, 0.22, 0.12), vec3(0.16, 0.25, 0.20), smoothstep(0.55, 0.9, g.g) * 0.5);
		rough = 0.36 + 0.3 * h.r;
		metal = 0.9;
	} else if (m == 5) {
		c = vec3(0.014);
		rough = 0.7;
	} else if (m == 6) {
		c = mix(vec3(0.045, 0.085, 0.062), vec3(0.06, 0.05, 0.04), smoothstep(0.6, 0.9, h.g) * 0.6);
		rough = 0.5;
	} else {
		c = vec3(0.24, 0.225, 0.20) * (0.7 + 0.5 * g.r);
		rough = 0.85;
	}
	// the sky's and the rooms' light comes in by the opening alone, and into the corners little of it
	float deep = clamp((wpos.z - lo.z) / (hi.z - lo.z), 0.0, 1.0);
	vec3 d = min(wpos - lo, hi - wpos) + abs(n) * 9.0;
	d.z = hi.z - wpos.z + abs(n.z) * 9.0;
	float ao = smoothstep(-0.10, 0.30, min(d.x, min(d.y, d.z)));
	vec3 amb = art_ambient(vec3(wpos.x, wpos.y, lo.z - 0.35), vec3(0.0, 0.0, -1.0));
	float open = mix(0.75, 0.22, deep) * mix(0.35, 1.0, 0.5 - 0.5 * n.z) * mix(0.45, 1.0, ao);
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	AO = mix(0.5, 1.0, ao);
	AO_LIGHT_AFFECT = 0.7;
	IRRADIANCE = vec4(amb * open, 1.0);
	RADIANCE = vec4(amb * open * 0.6, 1.0);
}
