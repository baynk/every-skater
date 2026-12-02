// Baked light for things that move. Recipe for any spatial shader:
//   #include "res://art/shaders/ambient.gdshaderinc"
//   in fragment():  IRRADIANCE = vec4(art_ambient(world_position, world_normal), 1.0);
//                   RADIANCE = art_reflect(world_position, world_normal, CAMERA_POSITION_WORLD);      (in rooms: no sky in anything that shines)
// and once from script:  ArtDirector.bind_ambient(material)
// IRRADIANCE is multiplied by ALBEDO by the engine (no 1/pi), so the value is irradiance / pi.

uniform sampler3D art_vol_r : filter_linear, repeat_disable;      // L0, L1x, L1y, L1z of red
uniform sampler3D art_vol_g : filter_linear, repeat_disable;
uniform sampler3D art_vol_b : filter_linear, repeat_disable;
uniform sampler3D art_vol_l : filter_linear, repeat_disable;      // luminance alone, for reliefs
uniform vec4 art_vol_min[6];        // xyz lower corner of the probe box, w 1 if in use
uniform vec4 art_vol_size[6];       // xyz size of the box (first to last probe)
uniform vec4 art_vol_uv0[6];        // xyz texture coordinate of the first probe's centre
uniform vec4 art_vol_uv1[6];        // xyz texture coordinate of the last probe's centre
uniform bool art_vol_on = false;
uniform int art_vols = 1;           // how many of the boxes are in use
uniform vec3 art_room_lo[8];        // closed rooms
uniform vec3 art_room_hi[8];
uniform int art_rooms = 0;
uniform float art_mip = 0.0;        // texture(s, uv, art_mip): sharper reads where frames are added up in time (Metal ignores the viewport's own bias)
uniform vec3 art_cube[6];           // open-air fallback: +x -x +y -y +z -z

vec3 art_cube_at(vec3 n) {
	vec3 q = n * n;
	return q.x * (n.x > 0.0 ? art_cube[0] : art_cube[1]) + q.y * (n.y > 0.0 ? art_cube[2] : art_cube[3]) + q.z * (n.z > 0.0 ? art_cube[4] : art_cube[5]);
}

vec3 art_probe_at(vec3 p) {
	int k = 0;
	for (int i = art_vols - 1; i > 0; i--) {
		vec3 d = p - art_vol_min[i].xyz;
		if (min(d.x, min(d.y, d.z)) > 0.0 && all(lessThan(d, art_vol_size[i].xyz))) {
			k = i;
			break;
		}
	}
	vec3 q = clamp((p - art_vol_min[k].xyz) / art_vol_size[k].xyz, vec3(0.0), vec3(1.0));
	return mix(art_vol_uv0[k].xyz, art_vol_uv1[k].xyz, q.xzy);
}

// Coefficients of the L1 irradiance at p: rows r, g, b = (L0, L1x, L1y, L1z).
void art_probe(vec3 p, out vec4 r, out vec4 g, out vec4 b) {
	vec3 uvw = art_probe_at(p);
	r = textureLod(art_vol_r, uvw, 0.0);
	g = textureLod(art_vol_g, uvw, 0.0);
	b = textureLod(art_vol_b, uvw, 0.0);
}

// Light from L0 and L1 on a surface with the normal n. Where most of it comes from one side (beside a lamp, in a pipe) the straight line through
// L0 and L1 says less than nothing for the far side, so there a fit that is never black (Geomerics') takes over. Against the six measured sides of
// every probe: rms error 0.11 L0 in the open and 0.16 to 0.25 in rooms; the straight line alone 0.12 and 0.20 to 0.31, black on one side in 4 to 7 %.
vec3 art_sh(vec4 r, vec4 g, vec4 b, vec3 n) {
	vec3 l0 = max(vec3(r.x, g.x, b.x), vec3(1e-6));
	vec3 len = max(vec3(length(r.yzw), length(g.yzw), length(b.yzw)), vec3(1e-6));
	vec3 d = vec3(dot(r.yzw, n), dot(g.yzw, n), dot(b.yzw, n));
	vec3 k = min(len / (2.0 * l0), vec3(0.92));
	vec3 a = (1.0 - k) / (1.0 + k);
	vec3 w = 1.0 + 2.0 * k;
	vec3 f = l0 * (a + (1.0 - a) * (w + 1.0) * pow(clamp(0.5 + 0.5 * d / len, vec3(1e-4), vec3(1.0)), w));
	return max(mix(l0 + d, f, smoothstep(vec3(0.3), vec3(0.5), k)), vec3(0.0));
}

vec3 art_ambient(vec3 p, vec3 n) {
	if (!art_vol_on) {
		return art_cube_at(n);
	}
	vec4 r, g, b;
	art_probe(p, r, g, b);
	return art_sh(r, g, b, n);
}

// How far inside a closed room: 1 well inside, 0 in the open.
float art_inside(vec3 p) {
	float k = 0.0;
	for (int i = 0; i < art_rooms; i++) {
		vec3 d = min(p - art_room_lo[i], art_room_hi[i] - p);
		k = max(k, clamp(min(d.x, min(d.y, d.z)) * 1.5 + 0.5, 0.0, 1.0));
	}
	return k;
}

// For RADIANCE: what a surface mirrors in a room, from the baked light and so always soft. Out in the open the engine's own sky stands.
vec4 art_reflect(vec3 p, vec3 n, vec3 eye) {
	float k = art_vol_on ? art_inside(p) : 0.0;
	if (k <= 0.0) {
		return vec4(0.0);
	}
	vec4 r, g, b;
	art_probe(p, r, g, b);
	vec4 m = vec4(1.0, 1.5 * reflect(normalize(p - eye), n));
	return vec4(max(vec3(dot(r, m), dot(g, m), dot(b, m)), vec3(0.0)), k);
}

// Direction of the light at p: luminance alone.
vec4 art_lum(vec3 p) {
	return textureLod(art_vol_l, art_probe_at(p), 0.0);
}

// How much more or less light a bumped normal gets than the smooth one, from the direction the light comes from (l: art_lum).
float art_relief(vec4 l, vec3 n_smooth, vec3 n_bump) {
	float a = dot(l, vec4(1.0, n_bump));
	float c = dot(l, vec4(1.0, n_smooth));
	// where almost nothing comes from in front (a ceiling beside its own lamp) the ratio means nothing
	float q = (max(a, 0.0) + 0.02 * l.x) / (max(c, 0.12 * l.x) + 0.02 * l.x);
	return mix(1.0, q, smoothstep(0.10, 0.45, c / max(l.x, 1e-5)));
}
