shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, shadows_disabled;
// The dams beyond the walls (tools/art/dam.py): granite in courses, the water that comes down it. Too far off for the sun's shadow map and for the
// lightmap: how much sun and sky reach a place is baked, for the faces in `light` (UV2; r sun, g sky, b dirt, a moss), for the rest in COLOR.
#include "res://art/shaders/ambient.gdshaderinc"
uniform sampler2D stone_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D light : repeat_disable, filter_linear_mipmap_anisotropic;
uniform float tile = 2.0;
uniform vec3 stone_tint = vec3(1.0);
uniform vec3 sun_col = vec3(1.0);
uniform float haze = 0.0;
varying vec3 wpos;
varying vec3 wnrm;
varying flat float is_face;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	is_face = UV2.x >= 0.0 ? 1.0 : 0.0;
}

float hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec4 l = vec4(COLOR.r, COLOR.g, 0.25, 0.1);
	float tone = COLOR.b;
	float kind = COLOR.a;
	float water = 0.0;
	if (is_face > 0.5) {
		l = texture(light, UV2);
		tone = 0.5;
		kind = 0.0;
		water = COLOR.r;
	}
	// courses of 0.75 m, stones of one and a half
	vec2 q = UV / vec2(1.55, 0.75);
	q.x += 0.5 * mod(floor(q.y), 2.0) + 0.23 * hash2(vec2(floor(q.y), 1.3));
	vec2 id = floor(q), f = fract(q);
	vec2 fw = fwidth(q);
	float fine = 1.0 - smoothstep(0.35, 1.0, max(fw.x, fw.y));
	vec2 e = min(f, 1.0 - f) * vec2(1.55, 0.75);
	vec2 aa = fwidth(UV) + 1e-4;
	float joint = max(1.0 - smoothstep(0.02, 0.02 + aa.x, e.x), 1.0 - smoothstep(0.02, 0.02 + aa.y, e.y)) * min(1.0, 0.05 / max(aa.x, aa.y));
	float r = hash2(id) - 0.5;
	vec3 a = texture(stone_a, UV / tile).rgb * stone_tint;
	a *= 1.0 + (0.34 * r + 0.16 * (hash2(id.yx * 1.7 + 3.0) - 0.5)) * fine;
	vec4 g1 = texture(grunge, UV * vec2(0.021, 0.013) + 0.2);
	vec4 g2 = texture(grunge, UV * 0.11);
	a *= 0.74 * (0.72 + 0.38 * g1.g + 0.30 * g2.g);                    // stone that has stood in spray for a hundred years: dark beside the white of the water
	a *= mix(1.0, 0.55, joint);
	a *= 0.45 + 1.1 * tone;
	// what ran down it: soot and water dark, lime pale
	float runs = texture(grunge, UV * vec2(0.23, 0.021) + 0.5).b;
	a = mix(a, a * vec3(0.46, 0.44, 0.41), clamp(l.b * 0.95, 0.0, 1.0));
	float lime = smoothstep(0.62, 0.80, runs) * smoothstep(0.50, 0.75, g1.r * 0.6 + g2.r * 0.4) * is_face;
	a = mix(a, vec3(0.50, 0.48, 0.44), lime * 0.55);
	a = mix(a, vec3(0.055, 0.062, 0.022) * (0.6 + 0.8 * g2.g), clamp(l.a * 0.85, 0.0, 0.85));
	if (kind > 0.75) {
		a = vec3(0.035, 0.034, 0.033);
	} else if (kind > 0.25) {
		a = vec3(0.085, 0.094, 0.105) * (0.7 + 0.5 * g2.g);
	}
	float rough = 0.9;
	float spec = 0.25;
	vec3 n = wnrm;
	float foam = 0.0;
	if (is_face > 0.5) {
		// beside the water the stone is wet
		float damp = smoothstep(0.0, 0.25, water) * 0.75 + smoothstep(0.40, 0.62, runs) * 0.35 * smoothstep(0.0, 6.0, UV.y);
		a *= mix(1.0, 0.45, clamp(damp, 0.0, 1.0));
		rough = mix(rough, 0.45, clamp(damp, 0.0, 1.0));
	}
	if (water > 0.005 && UV.y > -0.9) {
		// seconds since it left the lip: what it looks like goes down with it, faster and faster, and is drawn out by that
		float y = max(UV.y, 0.0);
		float t = (sqrt(2.2 * 2.2 + 2.0 * 5.6 * y) - 2.2) / 5.6;
		float s = UV.x;
		float wander = (texture(grunge, vec2(s * 0.05, t * 0.21 - TIME * 0.11)).g - 0.5) * 1.2;
		float ropes = texture(grunge, vec2(s * 0.085 + 0.1, 0.37 + t * 0.012)).g;
		float n1 = texture(grunge, vec2((s + wander) * 0.19, (t - TIME) * 0.16)).g;
		float n2 = texture(grunge, vec2((s + wander * 0.6) * 0.55 + 0.4, (t - TIME) * 0.45)).g;
		float n3 = texture(grunge, vec2(s * 1.5, (t - TIME) * 1.1)).a;
		float m = ropes * 0.34 + n1 * 0.34 + n2 * 0.24 + n3 * 0.16;
		float th = mix(0.70, 0.45, smoothstep(0.10, 2.0, t)) + (1.0 - water) * 0.22;
		foam = smoothstep(th - 0.10, th + 0.14, m);
		foam *= smoothstep(0.0, 0.12, water);
		float film = smoothstep(0.02, 0.2, water);
		// clear over the lip, then torn to white
		a = mix(a, mix(vec3(0.030, 0.042, 0.040), vec3(0.15, 0.18, 0.18), smoothstep(0.2, 1.2, t)), film * 0.75);
		// it falls from course to course: each throws it out, under each there is a little shade
		float rung = UV.y / 1.5 + (ropes - 0.5) * 1.3 + (n1 - 0.5) * 0.55;
		float rungs = 1.0 - smoothstep(0.22, 0.75, fwidth(UV.y / 1.5));
		float thrown = mix(0.96, mix(0.66, 1.06, smoothstep(0.02, 0.50, fract(rung))), rungs * smoothstep(0.5, 1.4, t));
		a = mix(a, mix(vec3(0.34, 0.37, 0.39), vec3(0.62, 0.64, 0.65), smoothstep(th - 0.02, th + 0.22, m)) * thrown, foam);
		rough = mix(mix(rough, 0.18, film), 0.75, foam);
		spec = 0.45;
		n = normalize(n + vec3(n2 - 0.5, (n1 - 0.5) * 0.8, n3 - 0.5) * 0.9 * film);
		l.r = mix(l.r, max(l.r, 0.12), foam);
	}
	ALBEDO = a;
	ROUGHNESS = rough;
	SPECULAR = spec;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float vis = max(l.r, 0.04);
	AO = vis;
	AO_LIGHT_AFFECT = 1.0;
	// the sky it sees, and the sunlit hills and water that are under the rest
	vec3 amb = art_cube_at(n) * l.g + sun_col * vec3(0.060, 0.050, 0.030) * (0.35 + 0.65 * (1.0 - l.g));
	IRRADIANCE = vec4((amb * (1.0 + 0.6 * foam)) / vis, 1.0);
}
