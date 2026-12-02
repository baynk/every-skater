shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, shadows_disabled, world_vertex_coords, specular_disabled;
// A tree as one upright card that turns to the camera. Instance custom: cell (+0.5 mirrored), tone, hue.
#include "res://art/shaders/ambient.gdshaderinc"
#include "res://art/shaders/tree.gdshaderinc"
uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D tex_n : repeat_disable, filter_linear_mipmap;
uniform float cut = 0.40;
varying flat vec3 right;
varying flat vec3 toward;
varying flat vec3 tone;
varying flat float conifer;
varying flat float flip;
varying flat float top;                                // how far up it goes (1; less: broken off)
varying vec2 at;
varying flat float self;                               // which one it is, 0..1
varying flat vec2 cell_at;                             // the corner of its picture in the atlas

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float clump(vec2 p) {
	vec2 i = floor(p), f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[1].xyz), wide = length(MODEL_MATRIX[0].xyz);
	vec3 to = CAMERA_POSITION_WORLD - c;
	to.y = 0.0;
	to = normalize(to + vec3(1e-4, 0.0, 0.0));
	right = vec3(to.z, 0.0, -to.x);
	toward = to;
	float cell = floor(INSTANCE_CUSTOM.x);
	flip = fract(INSTANCE_CUSTOM.x) > 0.25 ? -1.0 : 1.0;
	conifer = (cell > 9.5 && cell < 12.5) ? 1.0 : 0.0;
	// no fir stands quite upright, and none as its neighbour
	float own = fract(c.x * 0.731 + c.z * 0.417);
	self = own;
	float lean = conifer * (own - 0.5) * (own > 0.93 || own < 0.06 ? 0.34 : 0.10);
	// a wood of one kind is not one tree many times: narrow ones and broad ones, in patches of an age
	float patch_ = clump(c.xz * 0.030);
	wide *= mix(1.0, mix(0.74, 1.75, clamp(0.45 * patch_ + 0.75 * fract(own * 13.7) * fract(own * 5.3), 0.0, 1.0)), conifer);
	s *= mix(1.0, 0.80 + 0.20 * fract(own * 23.1), conifer);
	VERTEX = c + right * ((UV.x - 0.5) * wide + lean * (1.0 - UV.y) * s) + vec3(0.0, (1.0 - UV.y) * s, 0.0);
	float hue = INSTANCE_CUSTOM.z;
	bool broken = conifer > 0.5 && hue < -1.5;
	hue = broken ? hue + 2.0 : hue;
	top = broken ? 0.50 + 0.28 * fract(own * 7.7) : 2.0;
	at = vec2(UV.x, 1.0 - UV.y);
	vec2 u = vec2(flip > 0.0 ? UV.x : 1.0 - UV.x, UV.y);
	u = clamp(u, vec2(0.004), vec2(0.996));
	cell_at = vec2(mod(cell, 4.0), floor(cell / 4.0)) * 0.25;
	UV = u * 0.25 + cell_at;
	tone = vec3(INSTANCE_CUSTOM.y) * mix(vec3(1.0), hue > 0.0 ? vec3(1.10, 0.88, 0.72) : vec3(0.95, 1.06, 1.0), min(abs(hue), 1.0) * 0.8);
	// (a hue beyond 1 on a conifer: a larch, turned)
	// (and a poplar, 9, turns yellow, never red)
	bool poplar = cell > 8.5 && cell < 9.5;
	tone *= poplar ? mix(vec3(1.0, 0.98, 0.9), vec3(0.66, 0.84, 0.66), fract(c.x * 0.37 + c.z * 0.61)) : conifer > 0.5 ? mix(vec3(1.0), vec3(4.1, 2.05, 0.62), clamp(hue - 1.0, 0.0, 1.4) / 1.4) : tree_turned(c.xz);
	// (and no hill is one green: bluish, olive and brown companies)
	tone *= mix(vec3(1.0), mix(mix(vec3(0.70, 0.92, 1.04), vec3(0.98, 1.0, 0.92), smoothstep(0.25, 0.55, patch_)), vec3(1.34, 1.06, 0.74), smoothstep(0.55, 0.85, patch_)) * (0.82 + 0.36 * fract(own * 9.1)), conifer * step(hue, 1.0));
	NORMAL = to;
}

void fragment() {
	vec2 uv = UV;
	float gone = 0.0;
	if (conifer > 0.5) {
		// its own outline: fuller or leaner towards the top, either side its own way, and here and there a branch less
		float k = fract(self * 31.7) * 2.0 - 1.0, side = sign(at.x - 0.5);
		float g = 1.0 + 0.75 * k * (at.y - 0.40) + 0.15 * sin(at.y * 9.0 + self * 40.0 + side) + 0.10 * sin(at.y * 23.0 + self * 90.0 - 2.0 * side);
		float x = clamp(0.5 + (at.x - 0.5) * clamp(g, 0.55, 1.8), 0.004, 0.996);
		uv.x = (flip > 0.0 ? x : 1.0 - x) * 0.25 + cell_at.x;
		gone = step(0.86, hash(vec2(floor(at.y * 13.0 + self * 5.0), side + self * 17.0))) * smoothstep(0.06, 0.12, abs(at.x - 0.5)) * step(at.y, 0.9);
	}
	float sharper = exp2(art_mip * 0.5);
	vec4 a = textureGrad(tex, uv, dFdx(UV) * sharper, dFdy(UV) * sharper);
	vec4 m = textureGrad(tex_n, uv, dFdx(UV), dFdy(UV));
	// broken off: a splintered end, the stem standing up a little higher than the branches
	float end = top + 0.05 * sin(at.x * 61.0 + top * 40.0) - 0.16 * smoothstep(0.02, 0.16, abs(at.x - 0.5));
	ALPHA = at.y > end ? 0.0 : a.a * (1.0 - gone);
	ALPHA_SCISSOR_THRESHOLD = cut;
	vec3 nn = normalize(m.xyz * 2.0 - 1.0 + vec3(0.0, 0.05, 0.0));
	vec3 nw = normalize(right * nn.x * flip + vec3(0.0, nn.y, 0.0) + toward * nn.z);
	vec3 alb = a.rgb * tone;
	float op = m.a;
	ALBEDO = alb * mix(0.55, 1.0, smoothstep(0.1, 0.5, op));
	ROUGHNESS = 0.9;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	BACKLIGHT = alb * vec3(1.15, 1.0, 0.6) * mix(0.75, 0.25, conifer) * smoothstep(0.1, 0.6, op);
	vec3 e = art_cube_at(nw) * 0.7 + art_cube_at(vec3(0.0, 1.0, 0.0)) * 0.2;
	IRRADIANCE = vec4(e * mix(0.18, 1.15, op), 1.0);
}
