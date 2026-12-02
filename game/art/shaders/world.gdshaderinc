// The world's surfaces. Variants set defines, then include this.
//   HEX      unstructured scan: two offset reads blended, so it never repeats
//   SECOND   a second set laid over the first by a low-frequency mask and height
//   PANEL    joints cut by the shader (ashlar, slabs, kerb stones, pours)
//   COURSED  scan with a layout of its own (brick, tile): large-scale toning only
//   METAL    tex_n.a is metalness
//   PAINTED  painted steel: rust runs, bare edges
//   SKATED   transitions and floors: wheel marks and polish
//   WORN     tiles that come up and go along the lines people ride
//   COAT     an old coat of paint or limewash on concrete: two colours, one above the other, and the line between; worn where feet and wheels go
//   PEEL     thick paint (set A) torn off a substrate (set B): foot, arrises, patches
//   RIVET    a pipe of riveted rings (u along it, v round it): laps, heads, rust that comes out of them, scale below the old water line
#include "res://art/shaders/ambient.gdshaderinc"

uniform sampler2D tex_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float tile_a = 2.0;
#ifdef SECOND
uniform sampler2D tex_b : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_bn : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float tile_b = 2.0;
uniform float second_bias = 0.5;
uniform float second_soft = 0.25;
uniform vec3 tint_b = vec3(1.0);
#endif
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap;
uniform sampler2DArray lightmap : filter_linear, repeat_disable;
uniform sampler2DArray masks : filter_linear_mipmap, repeat_disable;
uniform bool has_masks = false;

uniform vec3 tint = vec3(1.0);
uniform float sat = 1.0;
uniform float macro = 0.18;            // strength of the low-frequency tone changes
uniform vec3 stain_color = vec3(0.36, 0.34, 0.31);
uniform float stain = 0.25;
uniform float rough_mul = 1.0;
uniform float rough_add = 0.0;
uniform float bump = 1.0;
uniform float spec = 0.5;
uniform float edge_light = 0.25;       // how much paler worn arrises are
uniform float grain = 0.5;             // fine grit seen from close by
uniform float light_gain = 1.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
// whoever rides and his board, which keep the sky's light off what is near (follow.gd): 0 a ball round all of him: middle, radius (0: nobody),
// 1 the same round the board, 2-11 tubes (trunk, thighs, shins, forearms, feet, board): one end, radius, 12-21 their direction, length,
// 22-24 balls (hips, hands): middle, radius
uniform vec4 body[25];
uniform sampler2D moss_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float moss = 0.0;              // on feet, tops and faces away from the sun
uniform vec4 bricks = vec4(0.0);       // columns and rows per tile, phase of the rows: every brick gets a tone of its own
uniform vec2 brick_ph = vec2(0.0);     // phase of the columns in even and odd rows
uniform vec3 course = vec3(0.0);       // rows per tile, phase of the rows, bricks per tile: courses are shifted along so nothing repeats
uniform float salts = 0.0;             // white bloom on brick
uniform float part_var = 0.0;          // every loose piece (brick, stone) has a tone of its own
#ifdef PANEL
uniform vec2 panel_size = vec2(1.4, 0.0);
uniform float panel_bond = 0.0;
uniform float joint_w = 0.006;
uniform float joint_depth = 0.5;
uniform vec3 joint_color : source_color = vec3(0.23, 0.21, 0.19);
uniform float panel_var = 0.10;
uniform float arris = 0.010;
uniform bool panel_axis = false;       // joints across the block's long axis where the mesh gives one
uniform vec2 ties = vec2(0.0);         // holes the forms were tied through, from one to the next across and up (0: none); whole parts of a panel
#endif
uniform sampler2D marks_tex : repeat_enable, filter_linear_mipmap;
uniform float kicks = 0.0;             // scuffs low on walls
#ifdef SKATED
uniform sampler2D traffic : repeat_disable, filter_linear;
uniform vec4 traffic_box = vec4(0.0, 0.0, -1.0, -1.0);
uniform float marks = 0.5;
uniform float polish = 0.5;
uniform float gum = 0.0;
uniform float tread = 0.0;             // how much darker and smoother the lines are that everybody takes
#endif
#ifdef WORN
uniform float worn_n = 8.0;            // tiles to a repeat
uniform float worn = 0.5;
uniform vec3 bed_color : source_color = vec3(0.47, 0.45, 0.42);
#endif
#ifdef PEEL
uniform sampler2D tex_b : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_bn : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float tile_b = 2.0;
uniform vec3 tint_b = vec3(1.0);
uniform float peel = 0.30;
uniform float peel_foot = 0.5;
uniform float peel_edge = 0.5;
uniform float peel_scale = 1.0;        // below 1: bigger patches
#endif
#ifdef COAT
uniform vec3 coat_a : source_color = vec3(0.5);
uniform vec3 coat_b : source_color = vec3(0.5);
uniform vec3 coat_l : source_color = vec3(0.1);
uniform vec4 coat_y = vec4(-100.0, 100.0, 0.06, 100.0);    // heights: from, where the colour changes, how wide the line there is, to
uniform float coat_wear = 0.30;        // below 0.35 whole but for a few spots, 0.5 half of it, 0.65 gone
uniform vec4 coat_worn = vec4(0.40, 0.30, 0.18, 0.10);     // and more of that where: many ride, arrises, the foot of walls, corners
uniform float coat_rough = 0.6;
uniform float coat_thick = 0.5;        // how much of the pores it fills
uniform vec4 sand_y = vec4(-100.0, -100.0, 0.0, 0.0);      // sand where the water last stood: lies from this height, up to that one no more, how thick
#endif
#ifdef RIVET
uniform float ring_len = 1.75;         // a ring of plates
uniform float pitch = 0.0802;          // from rivet to rivet; goes into the girth without a rest
uniform vec2 lap = vec2(3.45, 0.55);   // seams along the pipe: how far up the wall from the middle of the floor, how much farther on every other ring
uniform vec3 plate_color : source_color = vec3(0.33, 0.32, 0.30);
uniform vec3 scale_color : source_color = vec3(0.52, 0.50, 0.46);
uniform float scale_amount = 0.6;
#endif

varying vec3 wpos;
varying vec3 wnrm;
varying flat vec4 vcol;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vcol = COLOR;
}

// what is left of an even sky beside a tube: the closed form for a thin one (tools/art/contact.py holds it against rays)
float tube_shade(vec3 p, vec3 n, vec4 a, vec4 t) {
	vec3 q = a.xyz - p;
	float l1 = dot(q, t.xyz);
	float l2 = l1 + t.w;
	vec3 o = q - t.xyz * l1;
	float d2 = max(dot(o, o), a.w * a.w * 0.5);
	float i1 = 1.0 / (d2 + l1 * l1), i2 = 1.0 / (d2 + l2 * l2);
	float id = inversesqrt(d2);
	float k = dot(n, o) * ((l2 * i2 - l1 * i1) * id + atan(t.w, d2 * id + l1 * l2 * id) * id * id) + dot(n, t.xyz) * d2 * id * (i1 - i2);
	return 1.0 - clamp(k * a.w * 0.3183, 0.0, 0.80);
}

// the share of an even sky that a plate keeps off which begins right over a place and goes q of its height far (the closed form)
float plate_corner(vec2 q) {
	vec2 s = inversesqrt(1.0 + q * q);
	return (q.x * s.x * atan(q.y * s.x) + q.y * s.y * atan(q.x * s.y)) * 0.15915494;
}

float plate_part(vec2 q) {
	return sign(q.x) * sign(q.y) * plate_corner(abs(q));
}

// what is left of the light under a board: the deck as a plate, trucks and wheels where they stand (tools/art/under_board.py holds it against rays: 0.03 off while it rolls, 0.01 in the air).
// touch: where a wheel stands on the ground, whose own light goes too, and a third of it right under the deck
float board_shade(vec3 p, vec3 n, vec4 a, vec4 t, out float touch) {
	touch = 0.0;
	vec3 q = p - (a.xyz + t.xyz * (t.w * 0.5));
	float tn = dot(t.xyz, n);
	vec3 e = t.xyz - n * tn;
	float flat_ = length(e);
	if (flat_ < 0.35) {
		return tube_shade(p, n, a, t);                                     // it stands on end
	}
	e /= flat_;
	float u = dot(q, e), v = abs(dot(q, cross(n, e)));
	float h = -dot(q, n) + u * tn / flat_;                                 // its nose may be up
	if (h < -0.02) {
		return 1.0;
	}
	u = abs(u);
	vec2 b = vec2(0.372 * flat_, 0.101);
	float k = 1.0 / max(h - 0.004, 0.004);
	float dark = plate_part((b - vec2(u, v)) * k) + plate_part((b + vec2(u, -v)) * k) + plate_part((b + vec2(-u, v)) * k) + plate_part((b + vec2(u, v)) * k);
	float low = exp(-max(h - 0.083, 0.0) * 33.0);
	if (low > 0.02) {
		float du = u - 0.19 * flat_;
		float x = du * 22.0, y = max(v - 0.060, 0.0) * 36.0;
		dark = 1.0 - (1.0 - dark) * (1.0 - 0.32 * low * exp(-x * x - y * y));
		x = du * 62.0;
		y = max(abs(v - 0.0865) - 0.008, 0.0) * 100.0;
		touch = low * exp(-x * x - y * y);
		dark = 1.0 - (1.0 - dark) * (1.0 - 0.97 * touch);
		// lamps and a low sun shine in under it from one side only: some of theirs goes as well, or it floats in their light
		touch = max(touch, 0.42 * low * clamp(dark, 0.0, 1.0) * clamp(dark, 0.0, 1.0));
	}
	return 1.0 - clamp(dark, 0.0, 1.0);
}

float body_shade(vec3 p, vec3 n, out float touch) {
	touch = 0.0;
	vec3 c = body[0].xyz - p;
	vec3 b = body[1].xyz - p;
	float near_c = body[0].w * body[0].w - dot(c, c);
	float near_b = body[1].w * body[1].w - dot(b, b);
	if (max(near_c, near_b) <= 0.0) {
		return 1.0;
	}
	float k = 1.0;
	if (near_c > 0.0) {
		for (int i = 2; i < 11; i++) {
			k *= tube_shade(p, n, body[i], body[i + 10]);
		}
		for (int i = 22; i < 25; i++) {
			vec3 d = body[i].xyz - p;
			float l2 = max(dot(d, d), 1e-4);
			k *= 1.0 - clamp(dot(n, d) * inversesqrt(l2) * body[i].w * body[i].w / l2, 0.0, 0.75);
		}
		k = mix(1.0, k, min(near_c * 2.0, 1.0));
	}
	// a wall beside him is lit from past him on every side; and nothing goes black, however close he is
	k = max(mix(1.0, k, 0.5 + 0.5 * abs(n.y)), 0.32);
	// but right under his board it is as dark as it is
	if (near_b > 0.0) {
		float f = min(near_b * 4.0, 1.0);
		k *= mix(1.0, board_shade(p, n, body[11], body[21], touch), f);
		touch *= f;
	}
	return max(k, 0.06);
}

// what a tube covers of a wide light that comes from d (0 none of it, 1 all); tools/art/contact.py: cone
float tube_cover(vec3 p, vec3 d, vec4 a, vec4 t) {
	vec3 o = p - a.xyz;
	float od = dot(o, d), dt = dot(d, t.xyz), ot = dot(o, t.xyz);
	float s = clamp((ot - od * dt) / max(1.0 - dt * dt, 1e-3), 0.0, t.w);
	vec3 q = a.xyz + t.xyz * s - p;
	float h = dot(q, d);
	if (h < 0.0) {
		return 0.0;
	}
	float v = clamp(0.5 - 1.15 * (length(q - d * h) - a.w) / max(h, 0.02), 0.0, 1.0);
	// a thin thing far off covers little of a wide light
	return v * v * (3.0 - 2.0 * v) * min(1.0, a.w * 1.8 / (0.18 + 0.42 * h));
}

// the share he keeps off of what comes from where most of the light here comes from (d): the soft shadow of a man under a lamp, before a window, under a strip of sky
float body_cast(vec3 p, vec3 d) {
	if (body[0].w <= 0.0) {
		return 0.0;
	}
	vec3 c = body[0].xyz - p;
	float h = dot(c, d);
	float R = body[0].w - 0.40;
	vec3 o = c - d * h;
	float reach = R + 0.55 * max(h, 0.0);
	if (h < -R || dot(o, o) > reach * reach) {
		return 0.0;
	}
	float v = 0.0;
	for (int i = 2; i < 12; i++) {
		v += tube_cover(p, d, body[i], body[i + 10]);
	}
	return min(v, 0.92) * smoothstep(4.2, 1.6, h) * smoothstep(0.0, 0.25, reach - length(o));
}

float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec4 hex_read(sampler2D s, vec2 uv, vec2 dx, vec2 dy, vec4 o, float f) {
	if (f < 0.004) {
		return textureGrad(s, uv + o.xy, dx, dy);
	}
	if (f > 0.996) {
		return textureGrad(s, uv + o.zw, dx, dy);
	}
	return mix(textureGrad(s, uv + o.xy, dx, dy), textureGrad(s, uv + o.zw, dx, dy), f);
}

// the same noise laid from the plan on floors and from the face on walls, changing over gently on a curve
vec4 ground(float s, float o, float fl, vec2 a, vec2 ax, vec2 ay, vec2 b, vec2 bx, vec2 by) {
	if (fl <= 0.0) {
		return textureGrad(grunge, a * s + o, ax * s, ay * s);
	}
	if (fl >= 1.0) {
		return textureGrad(grunge, b * s + o, bx * s, by * s);
	}
	return mix(textureGrad(grunge, a * s + o, ax * s, ay * s), textureGrad(grunge, b * s + o, bx * s, by * s), fl);
}

#ifdef PEEL
float peel_field(vec2 q) {
	vec4 a = texture(grunge, q * 0.42 + 0.17);
	vec4 b = texture(grunge, q * 1.9 + 0.53);
	float c = texture(grunge, q * 6.1).a;
	return a.g * 0.50 + b.g * 0.28 + c * 0.16 + b.a * 0.06;
}
#endif

#ifdef PANEL
// x joint cover, y cell random, zw slope of the arris in (u, v)
vec4 panels(vec2 p, vec2 size, float bond, float jw, out float jd) {
	vec2 aa = max(fwidth(p) * exp2(art_mip), vec2(1e-4));
	vec2 d = vec2(1e3);
	vec2 s = vec2(0.0);
	vec2 id = vec2(0.0);
	float qx = p.x / size.x;
	if (size.y > 0.0) {
		float qy = p.y / size.y;
		id.y = floor(qy);
		qx += bond * mod(id.y, 2.0) + (hash12(vec2(id.y, 3.7)) - 0.5) * 0.3 * bond;
		float fy = fract(qy);
		d.y = min(fy, 1.0 - fy) * size.y;
		s.y = fy < 0.5 ? -1.0 : 1.0;
	}
	id.x = floor(qx);
	float fx = fract(qx);
	d.x = min(fx, 1.0 - fx) * size.x;
	s.x = fx < 0.5 ? -1.0 : 1.0;
	vec2 w = vec2(jw * 0.5);
	vec2 j = (1.0 - smoothstep(w - aa * 0.5, w + aa, d)) * min(vec2(1.0), jw / aa);
	vec2 sl = s * (1.0 - smoothstep(w, w + vec2(arris), d)) * step(aa, vec2(arris));
	jd = min(d.x, d.y);
	return vec4(max(j.x, j.y), hash12(id + 17.0), sl);
}
#endif

void fragment() {
	vec2 uv = UV;
	float rnd = vcol.a;
	float up = wnrm.y;
#ifndef COURSED
	vec2 uo = uv + floor(vec2(rnd * 61.0, rnd * 373.0)) * 0.37;
#else
	vec2 uo = uv;
#endif
	// large-scale tone: from the plan on floors, from the face on walls
	float fl = smoothstep(0.62, 0.90, abs(up));
	vec2 wm = wpos.xz;
	float mip = exp2(art_mip);
	vec2 ux = dFdx(uo) * mip, uy = dFdy(uo) * mip, wx = dFdx(wm) * mip, wy = dFdy(wm) * mip;
	float px = (length(ux) + length(uy)) / mip;
	vec2 mu = fl > 0.5 ? wm : uo;
	vec4 g1 = vec4(0.5), g2 = g1, g3 = g1;
	//[ground
	g1 = ground(0.043, 0.0, fl, uo, ux, uy, wm, wx, wy);
	g2 = ground(0.23, 0.37, fl, uo, ux, uy, wm, wx, wy);
	g3 = ground(0.0113, 0.71, fl, uo, ux, uy, wm, wx, wy);
	//ground]
	float wall = 1.0 - smoothstep(0.40, 0.58, abs(up));

	float inside0 = art_vol_on ? art_inside(wpos) : 0.0;
	// ---- masks in lightmap space
	bool lit = UV2.x >= 0.0;
	vec3 luv = vec3(fract(UV2.x), UV2.y, floor(UV2.x));
	vec4 m = vec4(1.0, 0.0, 0.0, 0.0);
	//[mask
	if (lit && has_masks) {
		m = texture(masks, luv);
	}
	//mask]

#ifdef RIVET
	float r0 = floor(uv.x / ring_len);
	float fu = uv.x - r0 * ring_len;
	float far_half = step(ring_len * 0.5, fu);
	float du = fu - ring_len * far_half;                  // from the nearest seam round the pipe
	float odd = mod(r0 + far_half, 2.0);
	float sv = uv.y < 0.0 ? -1.0 : 1.0;
	float dv = abs(uv.y) - lap.x - lap.y * mod(r0, 2.0);   // from the seam along it, one on either side
	float high = 1.0 - smoothstep(0.05, 0.30, up);        // up there heads stand proud and laps run along; below all is flush
	float rv_fine = 1.0 - smoothstep(0.006, 0.018, px);
	// the nearest rivet: two rows beside each seam, one between two
	vec2 ha = vec2((abs(du) - 0.040) * sign(du), (fract(uv.y / pitch + 0.5 * step(0.0, du)) - 0.5) * pitch);
	vec2 hb = vec2((fract(uv.x / pitch + 0.5 * step(0.0, dv)) - 0.5) * pitch, (abs(dv) - 0.036) * sign(dv) * sv);
	vec2 hd = dot(ha, ha) < dot(hb, hb) || high < 0.5 ? ha : hb;
	float hl = length(hd);
	float seam_near = min(abs(du), mix(1.0, abs(dv), high));
	float seam_rust = exp(-seam_near * seam_near * 90.0) * 0.8 + exp(-hl * hl * 900.0) * 0.35;
#endif
	// ---- base set
	vec2 ta = uo / tile_a;
	vec4 A, N;
#ifdef HEX
	float k = (g1.g * 0.65 + g3.g * 0.35) * 9.0;
	float ia = floor(k), fa = fract(k);
	vec4 o = vec4(hash12(vec2(ia, 1.0)), hash12(vec2(ia, 2.0)), hash12(vec2(ia + 1.0, 1.0)), hash12(vec2(ia + 1.0, 2.0)));
	float fb = smoothstep(0.30, 0.70, fa);
	vec2 dx = ux / tile_a, dy = uy / tile_a;
#ifdef SECOND
	float over = g3.r * 0.55 + g1.r * 0.45 - second_bias;
#if defined(PANEL) && defined(SKATED) && !defined(RIVET)
	// laid in slabs: one in six has gone, the others are whole
	if (panel_size.y > 0.0) {
		vec2 sid = floor(uv / panel_size);
		over += hash12(sid * 1.31 + 9.0) < 0.17 ? 0.13 : -0.15;
	}
#endif
#ifdef RIVET
	// rust comes out of the seams and runs round; nodules of it stand anywhere
	float streak = textureGrad(grunge, vec2(uv.x * 0.62, uv.y * 0.11), ux * vec2(0.62, 0.11), uy * vec2(0.62, 0.11)).b;
	float nod = textureGrad(grunge, uv * 0.27 + 0.31, ux * 0.27, uy * 0.27).a;
	float drip = smoothstep(0.30, 0.80, streak) * exp(dv * 2.4) * step(dv, 0.0) * high;
	over = g1.r * 0.28 + g2.r * 0.30 + streak * 0.24 + nod * 0.18 + seam_rust * (0.06 + 0.22 * g1.g) + drip * 0.30 + smoothstep(0.80, 0.95, nod) * 0.10 - second_bias;
#endif
	A = vec4(0.5);
	N = vec4(0.5, 0.5, 0.8, 1.0);
	if (over < second_soft + 0.12) {
		A = hex_read(tex_a, ta, dx, dy, o, fb);
		N = hex_read(tex_n, ta, dx, dy, o, fb);
	}
#else
	A = hex_read(tex_a, ta, dx, dy, o, fb);
	N = hex_read(tex_n, ta, dx, dy, o, fb);
#endif
#elif defined(COURSED)
	{
		vec2 tdx = ux / tile_a, tdy = uy / tile_a;
		if (course.x > 0.0) {
			// every course starts somewhere else, by whole bricks
			ta.x += floor(hash12(vec2(floor(ta.y * course.x - course.y), 3.1)) * course.z) / course.z;
		}
		A = textureGrad(tex_a, ta, tdx, tdy);
		N = textureGrad(tex_n, ta, tdx, tdy);
	}
#else
	A = texture(tex_a, ta, art_mip);
	N = texture(tex_n, ta, art_mip);
#endif
	vec3 alb = A.rgb * tint;
	alb = mix(vec3(dot(alb, vec3(0.3, 0.6, 0.1))), alb, sat);
	alb *= 1.0 + (fract(rnd * 17.31) - 0.5) * 2.0 * part_var;
	alb *= mix(vec3(1.0), vec3(1.12, 0.98, 0.86), (fract(rnd * 5.77) - 0.5) * 2.0 * part_var);
	//[bricks
	if (bricks.x > 0.0) {
		float rr = ta.y * bricks.y - bricks.z;
		float r0 = floor(rr);
		float cc = ta.x * bricks.x - (mod(r0, 2.0) < 0.5 ? brick_ph.x : brick_ph.y);
		float c0 = floor(cc);
		float fc = fract(cc);
		float bw = smoothstep(0.0, 0.09, min(fc, 1.0 - fc)) * (1.0 - smoothstep(0.30, 0.75, fwidth(rr)));
		float b1 = hash12(vec2(c0, r0) + 17.0), b2 = hash12(vec2(c0, r0) * 1.37 + 5.0), b3 = hash12(vec2(c0, r0) * 2.11 + 41.0);
		alb *= 1.0 + bw * ((b1 - 0.5) * 0.34 - 0.30 * step(0.94, b2) + 0.16 * step(b2, 0.05));
		alb = mix(alb, alb * vec3(1.12, 0.97, 0.88), (b3 - 0.5) * bw);
	}
	//bricks]
	float h = A.a;
	vec2 nxy = N.xy * 2.0 - 1.0;
	float rough = N.z;
#ifdef METAL
	float ao = 1.0;
	float metal = N.w;
#else
	float ao = N.w;
	float metal = 0.0;
#endif

#ifdef RIVET
	{
		// an old black coat gone brown, thin in places
		alb *= 0.70 + 0.60 * (g2.g * 0.6 + g1.b * 0.4);
		alb = mix(alb, plate_color, 0.30 * smoothstep(0.45, 0.75, g2.b * 0.5 + nod * 0.5));
		// what the water left: pale below where it stood, the paler the lower, and a few lines where it stood longest
		float tide = up + (g2.g - 0.5) * 0.22 + (g1.g - 0.5) * 0.16;
		float sc = smoothstep(-0.22, 0.70, tide) * smoothstep(0.16, 0.66, g2.r * 0.36 + g1.b * 0.26 + streak * 0.26 + nod * 0.12 + 0.12);
		float line = smoothstep(0.05, 0.0, abs(tide + 0.14)) * 0.8 + smoothstep(0.03, 0.0, abs(tide - 0.20)) * 0.4 + smoothstep(0.03, 0.0, abs(tide + 0.42)) * 0.35;
		alb = mix(alb, scale_color * (0.70 + 0.60 * g2.g), sc * scale_amount);
		alb *= 1.0 - 0.5 * line * smoothstep(0.2, 0.7, g2.a * 0.5 + g1.b * 0.5);
		rough = mix(rough, 0.60, sc * scale_amount);
		nxy += (g2.rg - 0.5) * 0.10;
	}
#endif
#ifdef SECOND
	if (over > -second_soft - 0.12) {
		vec2 tb = uo / tile_b + 0.13;
		float fb2 = smoothstep(0.30, 0.70, fract(k + 0.5));
		float ic = floor(k + 0.5);
		vec4 o2 = vec4(hash12(vec2(ic, 5.0)), hash12(vec2(ic, 6.0)), hash12(vec2(ic + 1.0, 5.0)), hash12(vec2(ic + 1.0, 6.0)));
		vec2 sc = vec2(tile_a / tile_b);
		vec4 B = hex_read(tex_b, tb, dx * sc, dy * sc, o2, fb2);
		vec4 Bn = hex_read(tex_bn, tb, dx * sc, dy * sc, o2, fb2);
		float sm = smoothstep(-second_soft, second_soft, over + clamp((B.a - h) * 0.22, -0.12, 0.12));
#ifdef RIVET
		// the scan's own colours (it was a painted thing once) are not wanted: brown in the hollows, rust red on what stands up
		float bl = dot(B.rgb, vec3(0.45, 0.45, 0.1)) * 9.0;
		B.rgb = mix(vec3(0.020, 0.012, 0.009), vec3(0.098, 0.052, 0.032), smoothstep(0.15, 1.4, bl)) * (0.75 + 0.5 * g2.a);
		alb = mix(alb, B.rgb, sm * 0.92);
#else
		alb = mix(alb, B.rgb * tint_b, sm);
#endif
		nxy = mix(nxy, Bn.xy * 2.0 - 1.0, sm);
		rough = mix(rough, Bn.z, sm);
		ao = mix(ao, Bn.w, sm);
		h = mix(h, B.a, sm);
	}
#endif
	rough = rough * rough_mul + rough_add;
	nxy *= bump;
#ifdef RIVET
	{
		// every plate has a tone; the one that lies over ends in an arris
		float tone_p = hash12(vec2(r0, step(0.0, dv)) + 3.0) - 0.5;
		alb *= 1.0 + tone_p * 0.26;
		float eu = du - mix(0.078, -0.078, odd);
		float ev = dv - 0.070;
		float wl = max(0.0035, px * 0.7);
		float bu = 1.0 - smoothstep(wl, wl * 2.4, abs(eu));
		float bv = (1.0 - smoothstep(wl, wl * 2.4, abs(ev))) * high;
		float thin = clamp(0.0035 / wl, 0.15, 1.0);
		nxy.x += mix(1.0, -1.0, odd) * 0.75 * bu * thin;
		nxy.y -= 0.75 * bv * thin * sv;
		float under_lap = max((1.0 - smoothstep(0.0, 0.020, abs(eu))) * step(0.0, eu * mix(1.0, -1.0, odd)), (1.0 - smoothstep(0.0, 0.020, abs(ev))) * step(0.0, ev) * high);
		alb *= 1.0 - 0.55 * max(max(bu, bv) * thin, under_lap * 0.8);
		// heads
		float R = 0.0165;
		float head = 1.0 - smoothstep(R * 0.92, R * 1.04, hl);
		float ring = smoothstep(R * 2.1, R * 1.0, hl) * (1.0 - head);
		nxy += vec2(hd.x, -hd.y) / R * mix(0.10, 0.85, high) * head * rv_fine;
		alb *= 1.0 - mix(0.35, 0.60, high) * ring * rv_fine;
		// where wheels run they are bare and bright round the rim
		float worn_head = head * (1.0 - high) * rv_fine;
		alb = mix(alb, alb * 1.35 + 0.02, worn_head * smoothstep(0.35, 0.65, g2.a));
		alb *= 1.0 - 0.35 * (1.0 - smoothstep(0.0015, 0.004, abs(hl - R))) * (1.0 - high) * rv_fine;
	}
#endif

#ifdef PEEL
	float foot0 = wall * m.a;
	float gone = peel + peel_foot * foot0 * 0.55 + peel_edge * (vcol.r * 0.45 + m.g * 0.35) + (1.0 - m.r) * 0.10;
	vec2 pq = uv * peel_scale;
	float pf = peel_field(pq);
	float e0 = 0.004 * peel_scale;
	float pu = peel_field(pq + vec2(e0, 0.0)), pv = peel_field(pq + vec2(0.0, e0));
#ifdef COURSED
	gone += (h - 0.5) * 0.06;                              // off the faces of the bricks before it lets go of the joints
#endif
	float bare0 = smoothstep(gone + 0.014, gone - 0.014, pf);
	vec2 torn = (vec2(smoothstep(gone + 0.014, gone - 0.014, pu), smoothstep(gone + 0.014, gone - 0.014, pv)) - bare0);
#ifdef COURSED
	vec4 Sb = textureGrad(tex_b, ta, ux / tile_a, uy / tile_a), Sn = textureGrad(tex_bn, ta, ux / tile_a, uy / tile_a);      // the same bricks, unpainted
#else
	vec4 Sb = texture(tex_b, uv / tile_b + 0.2, art_mip), Sn = texture(tex_bn, uv / tile_b + 0.2, art_mip);
#endif
	// paint just above the tear is grubby and lifts
	float lipd = smoothstep(0.10, 0.0, pf - gone);
	alb = mix(alb, alb * vec3(0.80, 0.77, 0.72), lipd * 0.6);
	alb = mix(alb, Sb.rgb * tint_b, bare0);
	nxy = mix(nxy, Sn.xy * 2.0 - 1.0, bare0) + vec2(torn.x, -torn.y) * 1.3 * step(fwidth(uv.x) + fwidth(uv.y), 0.02);
	rough = mix(rough, Sn.z, bare0);
	ao = mix(ao, Sn.w, bare0);
#endif

	// ---- fine grit, close by
	float close = (1.0 - smoothstep(0.0022, 0.0075, length(ux) + length(uy))) * grain;
	//[grit
	if (close > 0.01) {
		vec2 gq = uo * 2.3 + rnd;
		vec4 d1 = textureGrad(grunge, gq, ux * 2.3, uy * 2.3);
		float d2 = textureGrad(grunge, gq * 2.71 + 0.4, ux * 6.23, uy * 6.23).a;
		float gr = d1.a * 0.6 + d2 * 0.4 - 0.5;
		alb *= 1.0 + gr * 0.40 * close;
		rough += gr * 0.12 * close;
		nxy += vec2(d1.a - d2, d1.r - d2) * 0.14 * close;
	}

	//grit]
	// ---- tone
	float tone = (g1.g - 0.5) * 0.55 + (g3.r - 0.5) * 0.45 + (g2.g - 0.5) * 0.25;
	alb *= 1.0 + tone * macro * 2.0;
	alb = mix(alb, alb * vec3(1.06, 1.0, 0.92), (g3.g - 0.5) * macro * 3.0);
	float st = smoothstep(0.45, 1.0, g1.r * 0.6 + g2.r * 0.4) * stain;
	alb = mix(alb, alb * stain_color * 1.7, st);
	rough = mix(rough, min(rough + 0.12, 1.0), st);

#ifdef PANEL
	vec2 pp = uv;
	vec2 psize = panel_size;
	vec2 caxis = vec2(1.0, 0.0);
	float across = 0.0;
	if (panel_axis && vcol.b > 0.001) {
		float ang = (floor(vcol.b * 255.0 + 0.5) - 1.0) / 254.0 * PI;
		caxis = vec2(cos(ang), sin(ang));
		// the end of a block is the face of its last stone, wherever along the block it falls: no joint runs in its plane
		across = smoothstep(0.80, 0.95, abs(dot(wnrm.xz, caxis)));
		pp = vec2(dot(wpos.xz - wnrm.xz * 0.03 * across, caxis), wpos.y);
		psize.y = 0.0;
	}
	float jd;
	vec4 pn = panels(pp, psize, panel_bond, joint_w, jd);
	pn.xzw *= 1.0 - across;
	jd += across;
	float pr = pn.y - 0.5;
	alb *= 1.0 + pr * panel_var * 2.0;
	alb = mix(alb, alb * vec3(1.05, 1.0, 0.94), (fract(pn.y * 7.3) - 0.5) * panel_var * 3.0);
	rough += (fract(pn.y * 13.7) - 0.5) * panel_var * 0.6;
	if (panel_axis && vcol.b > 0.001) {
		// the joint plane's slope, taken into the tangent frame
		vec3 ax = (VIEW_MATRIX * vec4(caxis.x, 0.0, caxis.y, 0.0)).xyz;
		nxy += vec2(dot(ax, TANGENT), dot(ax, BINORMAL)) * pn.z * joint_depth;
	} else {
		nxy += vec2(pn.z, -pn.w) * joint_depth;
	}
	if (ties.x > 0.0 && wall > 0.0) {
		vec2 tp = pp / ties;
		vec2 tq = (fract(tp) - 0.5) * ties;
		float th = hash12(floor(tp) * 1.7 + 3.0);
		float tl = length(tq);
		float tn = (1.0 - smoothstep(0.008, 0.024, px)) * wall;
		// plugged with mortar, or left open; a skirt of lime or rust below some
		float skirt = step(tq.y, 0.0) * exp(tq.y * 3.2) * smoothstep(0.038, 0.008, abs(tq.x + (g2.a - 0.5) * 0.035 - tq.y * (th - 0.5) * 0.06)) * step(0.42, fract(th * 7.31));
		alb = mix(alb, alb * (fract(th * 13.7) < 0.45 ? vec3(1.62, 1.56, 1.44) : vec3(0.60, 0.50, 0.41)), skirt * 0.95 * wall);
		float rim = 1.0 - smoothstep(0.024, 0.030, tl);
		float hole = 1.0 - smoothstep(0.0125, 0.0165, tl);
		float open = step(th, 0.62);
		alb = mix(alb, alb * 1.22, rim * tn * (1.0 - open) * 0.8);
		nxy += tq / 0.02 * vec2(1.0, -1.0) * 0.35 * (rim - hole) * open * tn;
		alb = mix(alb, vec3(0.012), hole * open * tn);
		ao *= 1.0 - 0.6 * hole * open * tn;
	}
	float dirtjoint = (1.0 - smoothstep(0.0, 0.05, jd)) * 0.25 * g2.r;
	alb = mix(alb, joint_color * (0.7 + 0.6 * g2.a), clamp(pn.x * 0.95 + dirtjoint, 0.0, 1.0));
	rough = mix(rough, 0.95, pn.x);
	ao *= 1.0 - pn.x * 0.5;
#endif

	if (salts > 0.0) {
		float sb = smoothstep(0.50, 0.78, texture(grunge, mu * 0.061 + 0.19).g * 0.55 + g2.a * 0.30 + g3.b * 0.25 + m.a * 0.12) * salts;
		alb = mix(alb, vec3(dot(alb, vec3(0.333))) * vec3(1.55, 1.5, 1.45) + 0.035, sb * 0.55);
	}

#ifdef COAT
	{
		float hand = (g2.a - 0.5) * 0.018;                     // the edge a brush leaves
		float yy = wpos.y + hand;
		float on = smoothstep(-0.006, 0.006, yy - coat_y.x) * smoothstep(-0.006, 0.006, coat_y.w - yy);
		float gone = coat_wear + coat_worn.y * vcol.r + coat_worn.z * m.a * wall + coat_worn.w * (1.0 - m.r);
#ifdef SKATED
		if (traffic_box.z > 0.0) {
			gone += coat_worn.x * textureLod(traffic, (wm - traffic_box.xy) / traffic_box.zw, 0.0).r * smoothstep(0.35, 0.75, up);
		}
#endif
		// large parts are off and small ones, and what is left ends where a flake came away: at once
		vec4 flake = textureGrad(grunge, uo * 2.3 + 0.63, ux * 2.3, uy * 2.3);
		float nf = g2.g * 0.24 + g1.r * 0.10 + g1.b * 0.08 + g3.g * 0.06 + flake.g * 0.20 + flake.a * 0.14 + h * 0.18;
		float fw = clamp(fwidth(nf), 0.008, 0.06);
		float keep = smoothstep(gone + 0.02 - fw, gone + 0.02 + fw, nf) * on;
		float lip = (1.0 - abs(2.0 * smoothstep(gone - 0.012 - fw, gone + 0.036 + fw, nf) - 1.0)) * on;
		vec3 cc = mix(coat_a, coat_b, smoothstep(-0.005, 0.005, yy - coat_y.y));
		cc = mix(cc, coat_l, 1.0 - smoothstep(0.5 * coat_y.z - 0.004, 0.5 * coat_y.z + 0.004, abs(yy - coat_y.y)));
		// bleached here, grubby there; thin where it is nearly through
		cc *= 0.80 + 0.40 * (g1.g * 0.5 + g2.r * 0.2 + g3.r * 0.3);
		cc = mix(cc, vec3(dot(cc, vec3(0.3, 0.6, 0.1))) * 1.12, 0.22 * g3.b);
		cc *= mix(0.80, 1.06, h);
		// what is left in the pores where it is off
		float veil = (1.0 - keep) * on * smoothstep(0.62, 0.30, h + (nf - 0.5)) * 0.30;
		alb = mix(alb, cc, keep * 0.95 + veil) * (1.0 - 0.30 * lip);          // the edge of a flake: its shade, and the dirt that sits there
		rough = mix(rough, coat_rough + (g2.g - 0.5) * 0.12, keep * 0.9);
		nxy *= 1.0 - coat_thick * keep;
		// close by it is no wash: crazed where it is brittle, dust and grit in it, wheels have dulled it in lines
		float nearby = 1.0 - smoothstep(0.004, 0.016, length(ux) + length(uy));
		if (nearby > 0.01 && keep > 0.01) {
			vec4 d1 = textureGrad(grunge, uo * 7.3 + 0.21, ux * 7.3, uy * 7.3);
			float craze = (1.0 - smoothstep(0.0, 0.028 + fwidth(flake.r), abs(flake.r - 0.5))) * smoothstep(0.42, 0.62, g2.r * 0.5 + g1.b * 0.5);
			float k_ = keep * nearby;
			alb *= 1.0 - 0.34 * craze * k_;
			alb *= 1.0 + (d1.a - 0.5) * 0.20 * k_;
			alb = mix(alb, alb * vec3(0.72, 0.69, 0.64), smoothstep(0.60, 0.80, d1.g * 0.6 + g2.a * 0.4) * 0.45 * k_);
			rough += (d1.r - 0.5) * 0.14 * k_;
			nxy += (d1.rg - 0.5) * 0.10 * k_ - vec2(craze * 0.08) * k_;
		}
		ao = mix(ao, 1.0, coat_thick * keep * 0.6);
		if (sand_y.z > 0.0 && wpos.y < sand_y.y && up > 0.80) {
			vec4 s0 = textureGrad(grunge, wm * 0.047 + 0.37, wx * 0.047, wy * 0.047);
			vec4 s1 = textureGrad(grunge, wm * 0.31 + 0.11, wx * 0.31, wy * 0.31);
			vec4 s2 = textureGrad(grunge, wm * 2.7, wx * 2.7, wy * 2.7);
			float lane = 0.0;
#ifdef SKATED
			if (traffic_box.z > 0.0) {
				lane = textureLod(traffic, (wm - traffic_box.xy) / traffic_box.zw, 0.0).r;
			}
#endif
			float fleck = s2.a * 0.45 + flake.a * 0.55;
			float q = s0.g * 0.62 + s0.r * 0.20 + s1.g * 0.22 + g2.r * 0.14 + (fleck - 0.5) * 0.12 - 0.14 * lane;
			float lies = smoothstep(0.590, 0.730, q) * (1.0 - smoothstep(sand_y.x, sand_y.y, wpos.y + (s1.r - 0.5) * 0.10)) * smoothstep(0.80, 0.97, up) * sand_y.z;
			// damp and rotted leaves in it, in clouds of every size (nothing that comes again after a step)
			vec3 sc = mix(vec3(0.270, 0.220, 0.152), vec3(0.150, 0.112, 0.072), smoothstep(0.44, 0.66, g2.g * 0.45 + s1.r * 0.35 + g1.b * 0.20));
			alb = mix(alb, sc * (0.78 + 0.44 * fleck), lies);
			rough = mix(rough, 0.96, lies);
			nxy = mix(nxy, (s2.rg - 0.5) * 0.6, lies * 0.8);
		}
	}
#endif

	float cav = 1.0 - m.r;
	float grime = smoothstep(0.15, 0.85, cav * 1.15 + (g2.r - 0.5) * 0.5 * cav * 2.0);
	float silt = smoothstep(0.70, 0.95, up) * (1.0 - 0.8 * inside0) * step(0.001, cav);
	alb = mix(alb, alb * vec3(0.42, 0.38, 0.33), grime * mix(0.75, 0.42, silt));
	rough = mix(rough, min(rough + 0.15, 1.0), grime);
	//[silt
	if (silt > 0.0 && cav > 0.06) {
		// washed and blown together at the foot of walls, kerbs and posts: pale grit, in tongues, with dark in it
		float q = cav * 1.5 + (g2.r - 0.5) * 0.55 + (g1.b - 0.5) * 0.35;
		vec4 gr1 = textureGrad(grunge, wm * 2.9, wx * 2.9, wy * 2.9);
		float lies = smoothstep(0.34, 0.62, q + (gr1.a - 0.5) * 0.30) * silt;
		vec3 c = mix(vec3(0.150, 0.128, 0.098), vec3(0.060, 0.048, 0.034), smoothstep(0.45, 0.62, g2.g * 0.6 + gr1.g * 0.4));
		alb = mix(alb, c * (0.60 + 0.80 * gr1.a), lies * 0.78);
		rough = mix(rough, 0.96, lies);
		nxy = mix(nxy, (gr1.rg - 0.5) * 0.55, lies * 0.7);
	}
	//silt]
	//[wall
	if (wall > 0.0) {
		// water and soot run from the top of a wall; dirt and kicks stand at its foot
		float sk = textureGrad(grunge, vec2(uv.x * 0.31 + rnd * 5.0, uv.y * 0.10), ux * vec2(0.31, 0.10), uy * vec2(0.31, 0.10)).b;
		float run = smoothstep(0.35, 0.9, sk + m.b * 0.35) * m.b * smoothstep(0.30, 0.70, g1.g * 0.7 + g3.g * 0.3) * wall;
		alb = mix(alb, alb * vec3(0.50, 0.47, 0.43), run * 0.65);
#ifdef PANEL
		if (psize.y > 1.0) {
			// water finds the joint between two lifts and brings the lime out with it
			float dj = (1.0 - fract(pp.y / psize.y)) * psize.y;
			float wj = exp(-dj * 2.2) * smoothstep(0.40, 0.68, sk * 0.8 + g1.g * 0.35) * wall;
			alb = mix(alb, alb * mix(vec3(1.75, 1.68, 1.55), vec3(0.48, 0.44, 0.38), step(0.55, fract(pn.y * 5.9))), wj * 0.8);
		}
#endif
		float foot = m.a * smoothstep(0.2, 0.8, g2.r * 0.6 + g1.b * 0.2 + m.a * 0.45) * wall;
		alb = mix(alb, alb * vec3(0.5, 0.45, 0.38), foot * 0.6);
		if (kicks > 0.0 && m.a > 0.04) {
			vec4 kk = textureGrad(marks_tex, uv.yx / 0.9 + rnd, ux.yx / 0.9, uy.yx / 0.9);
			float kc = (kk.r * 1.6 + kk.b * 1.2) * smoothstep(0.04, 0.30, m.a) * smoothstep(0.35, 0.65, g2.g * 0.6 + g1.g * 0.4);
			alb = mix(alb, vec3(0.035), clamp(kc * kicks * wall, 0.0, 0.75));
		}
	}

	//wall]
	//[moss
	if (moss > 0.0) {
		float shade = dot(wnrm.xz, vec2(0.788, -0.616)) * 0.5 + 0.5;
		float bm = wall > 0.5 ? m.a * 0.55 + m.b * 0.30 + shade * 0.30 : (up > 0.0 ? 0.35 + cav * 0.7 : 0.0);
		vec4 M = texture(moss_a, uv / 0.9);
		float mm = bm * moss + (g2.g - 0.5) * 0.75 + (g1.b - 0.5) * 0.55 + (M.a - 0.5) * 0.30;
		mm = smoothstep(0.46, 0.66, mm);
		alb = mix(alb, M.rgb * vec3(0.62, 0.60, 0.40), mm * 0.85);
		rough = mix(rough, 0.95, mm);
		nxy *= 1.0 - 0.5 * mm;
	}

	//moss]
#ifdef SKATED
	//[skated
	// wheels leave short dark arcs and long faint lines on slopes, and a dull shine where everyone rides
	float slope = smoothstep(0.998, 0.97, up) * smoothstep(0.02, 0.2, up);
	vec4 k1 = texture(marks_tex, uo / 2.4, art_mip);
	vec2 mdx = ux / 3.7, mdy = uy / 3.7;
	vec4 k2 = vec4(0.0);
	vec4 s2 = vec4(0.0);
	if (slope > 0.01) {
		k2 = textureGrad(marks_tex, uo / 3.7 + vec2(0.37, 0.61), mdx, mdy);
		s2 = textureGrad(grunge, vec2(uv.x * 0.35 + 0.3 + rnd, uv.y * 0.045 + 0.2), mdx * vec2(1.295, 0.167), mdy * vec2(1.295, 0.167));
	}
	float busy = smoothstep(0.30, 0.75, g3.g * 0.55 + g1.g * 0.45);
	float tr = 0.0;
	if (traffic_box.z > 0.0) {
		tr = textureLod(traffic, (wm - traffic_box.xy) / traffic_box.zw, 0.0).r * smoothstep(0.2, 0.6, up);
		busy = clamp(busy * 0.55 + tr * 0.75, 0.0, 1.0);
	}
#ifdef WORN
	{
		// a tile at a time: most worn first, a few for no reason; the bed is what was under them
		vec2 tq = ta * worn_n;
		vec2 ti = floor(tq), tf = fract(tq);
		float tw = fwidth(tq.x) + fwidth(tq.y);
		float fine = 1.0 - smoothstep(0.35, 1.1, tw);
		float n0 = textureLod(grunge, (ti + 0.5) / worn_n * tile_a * 0.19 + 0.4, 0.0).g;
		float want = smoothstep(0.42, 0.95, tr * 0.75 + (n0 - 0.5) * 0.9 + (g1.g - 0.5) * 0.6 + 0.17) * worn;
		float hh = hash12(ti * 1.31 + 7.0);
		vec2 ed = min(tf, 1.0 - tf);
		float crumb = smoothstep(0.10, 0.0, min(ed.x, ed.y)) * step(0.52, g2.a) * step(hh, want * 2.2 + 0.03);
		float gone1 = max(step(hh, want), crumb * 0.9);
		float gone = mix(want, gone1, fine);
		vec3 bed = bed_color * (0.62 + 0.55 * g2.g) * (0.85 + 0.3 * g2.a);
		float lip = smoothstep(0.07, 0.0, min(ed.x, ed.y)) * step(hh, want) * fine;
		// what stays goes pale and dull
		float dull = clamp(tr * 0.8 + want * 0.5, 0.0, 1.0);
		alb = mix(alb, mix(vec3(dot(alb, vec3(0.3, 0.6, 0.1))), alb, 0.62) * 1.08 + 0.006, dull * 0.8);
		rough = mix(rough, 0.58, dull * 0.6);
		alb = mix(alb, bed * (1.0 - 0.45 * lip), gone);
		rough = mix(rough, 0.86, gone);
		nxy = mix(nxy, (N.xy * 2.0 - 1.0) * 0.3 + vec2(g2.a - 0.5, g2.g - 0.5) * 0.25, gone);
		vec2 side = vec2(tf.x < 0.5 ? 1.0 : -1.0, tf.y < 0.5 ? -1.0 : 1.0) * vec2(smoothstep(0.06, 0.0, ed.x), smoothstep(0.06, 0.0, ed.y));
		nxy += side * 0.8 * step(hh, want) * fine;
	}
#endif
	float mk = (k1.r * 0.9 + k2.r * 0.7 + k1.b * 0.35 + k2.b * 0.3) * mix(0.45, 1.0, busy) * mix(0.55, 1.15, slope);
	mk += (k1.g * 0.35 + k2.g * 0.3) * slope;
	mk += smoothstep(0.45, 1.0, s2.b) * 0.45 * slope;
	alb = mix(alb, alb * vec3(0.36, 0.35, 0.345), clamp(mk * marks * (1.0 + 0.8 * tr), 0.0, 0.85));
#ifdef COURSED
	alb *= 1.0 - 0.14 * marks * smoothstep(0.35, 0.8, g2.g * 0.6 + g1.b * 0.4) * tr;
#else
	alb *= 1.0 - (0.14 * marks * smoothstep(0.35, 0.8, g2.g * 0.6 + g1.b * 0.4) + tread * smoothstep(0.15, 0.60, g2.g * 0.5 + g1.b * 0.5)) * tr;
#endif
	float pol = busy * polish * mix(0.7, 1.0, slope);
	rough = mix(rough, rough * 0.72, pol);
	alb = mix(alb, alb * 0.90, pol * 0.6);
	nxy *= 1.0 - 0.45 * pol;
	float trod = tr * min(tread * 3.0, 1.0);
	rough *= 1.0 - 0.34 * trod;
	nxy *= 1.0 - 0.45 * trod;
#ifdef PANEL
	{
		float idle = (1.0 - smoothstep(0.05, 0.30, tr)) * (1.0 - inside0) * step(0.9, up);
		float lush = smoothstep(0.46, 0.60, g1.g * 0.45 + g3.r * 0.25 + g2.b * 0.30);
		float jm = (1.0 - smoothstep(0.004, 0.030 + 0.05 * g2.a, jd)) * idle * lush;
		alb = mix(alb, vec3(0.040, 0.050, 0.018) * (0.6 + 0.9 * g2.g), jm * 0.85);
		rough = mix(rough, 0.95, jm);
	}
#endif
#ifdef COURSED
	// trod bricks are clean; where nobody goes they are dull and moss comes up between them
	float idle = min(tread * 3.0, 1.0) * (1.0 - smoothstep(0.03, 0.30, tr));
	float lush = smoothstep(0.38, 0.62, g1.g * 0.5 + g3.r * 0.3 + g2.b * 0.2);
	alb = mix(alb, alb * vec3(0.78, 0.84, 0.66), idle * (0.35 + 0.65 * lush)) * (1.0 + 0.16 * trod);
	float moss_in = idle * lush * smoothstep(0.62, 0.40, h);
	alb = mix(alb, vec3(0.045, 0.058, 0.018) * (0.6 + 0.8 * g2.g), moss_in * 0.85);
	rough = mix(rough, 0.95, moss_in);
#endif
	float spots = clamp(k1.a + k2.a, 0.0, 1.0) * gum;
	alb = mix(alb, mix(vec3(0.05), vec3(0.36, 0.34, 0.31), step(0.6, fract(g2.g * 7.0))), spots * 0.7);
	//skated]
#endif

	// ---- arrises
	//[arris
	float edge = vcol.r;
	float chip = 0.0;
	float near = 1.0 - smoothstep(0.004, 0.018, px);
	if (edge > 0.01 && near > 0.0) {
		chip = edge * smoothstep(0.30, 0.65, g2.a * 0.6 + textureLod(grunge, uv * 1.9, 1.0).a * 0.6);
	}
	chip = mix(edge * 0.35, chip, near);
	alb = mix(alb, mix(alb, vec3(dot(alb, vec3(0.333))) * 1.5 + 0.05, 0.6), chip * edge_light);
	float wax = vcol.g;
	alb = mix(alb, alb * vec3(0.36, 0.34, 0.33), wax * (0.55 + 0.35 * g2.b));
	rough = mix(rough, 0.28, wax * 0.7);
	//arris]

#ifdef PAINTED
	vec4 s3 = texture(grunge, vec2(uv.x * 0.5 + rnd * 3.0, uv.y * 0.12));
	float rr = smoothstep(0.55, 0.95, s3.b * 0.8 + g1.r * 0.3) * stain;
	alb = mix(alb, vec3(0.16, 0.075, 0.035) * (0.6 + 0.8 * g2.a), rr * 0.8);
	rough = mix(rough, 0.85, rr);
	// paint is gone from arrises in places, down to rust; only what is ground shines
	float bare = edge * smoothstep(0.50, 0.66, g2.a * 0.6 + g1.a * 0.4) * (1.0 - wax);
	alb = mix(alb, vec3(0.095, 0.052, 0.033) * (0.6 + 0.8 * g2.g), bare * 0.85);
	rough = mix(rough, 0.85, bare);
	alb = mix(alb, vec3(0.30, 0.29, 0.28), wax * 0.8);
	metal = mix(metal, 0.9, wax * 0.8);
	rough = mix(rough, 0.35, wax * 0.8);
#endif

	// ---- out
	// where the sun only grazes a face, every bump would sparkle
	nxy *= mix(0.45, 1.0, smoothstep(0.0, 0.30, abs(dot(wnrm, sun_dir))));
	nxy = clamp(nxy, vec2(-0.95), vec2(0.95));
	vec3 nt = vec3(nxy, sqrt(max(1.0 - dot(nxy, nxy), 0.05)));
	vec3 nv = normalize(TANGENT * nt.x + BINORMAL * nt.y + NORMAL * nt.z);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(nv, 0.0)).xyz);
	vec3 gw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	NORMAL = nv;
	ALBEDO = clamp(alb, vec3(0.0), vec3(0.95));
	ROUGHNESS = clamp(rough, 0.06, 1.0);
	METALLIC = metal;
	AO = ao;
	AO_LIGHT_AFFECT = 0.25;
	float under = 1.0;
	//[body
	float touch;
	under = body_shade(wpos, gw, touch);
	ALBEDO *= 1.0 - 0.80 * touch;
	//body]
	// where he keeps the sky off he is also what would be mirrored
	SPECULAR = spec * mix(0.25, 1.0, under);
	float inside = inside0;
	if (lit) {
		vec3 e = textureLod(lightmap, luv, 0.0).rgb;
		float rel = 1.0;
		vec4 l = vec4(1.0, 0.0, 0.0, 0.0);
		//[body
		vec3 bc = body[0].xyz - wpos;
		float by_him = body[0].w > 0.0 ? body[0].w + 2.6 - length(bc) : -1.0;
		//body]
		// the relief of what is far off is smaller than a pixel
		float seen = 1.0 - smoothstep(0.012, 0.018, px);
		//[relief
		// what is dull mirrors as much as it gets, whichever way it faces
		float gloss = inside * (1.0 - smoothstep(0.60, 0.72, rough));
		if (art_vol_on && (seen > 0.0 || gloss > 0.0)) {
			l = art_lum(wpos);
			rel = mix(1.0, clamp(art_relief(l, gw, nw), 0.35, 1.9), seen);
		}
		//relief]
		//[body
		if (art_vol_on && by_him > 0.0) {
			vec4 lb = art_lum(wpos);
			float len = length(lb.yzw);
			if (len > 1e-5) {
				float to = max(dot(lb.yzw, gw), 0.0);
				float f = min(1.6 * to / max(lb.x + to, 1e-5), 0.88) * min(by_him * 2.0, 1.0);
				if (f > 0.02) {
					e *= 1.0 - f * body_cast(wpos, lb.yzw / len);
				}
			}
		}
		//body]
		IRRADIANCE = vec4(e * light_gain * under * rel, 1.0);
		if (inside > 0.0) {
			float dir = 1.0;
			if (gloss > 0.0) {
				vec3 rw = reflect(normalize(wpos - CAMERA_POSITION_WORLD), nw);
				float el = max(dot(e, vec3(0.3, 0.5, 0.2)), 1e-4);
				// close to a lamp the volume knows more light than the surface gets
				dir = mix(1.0, clamp(dot(l, vec4(1.0, 1.5 * rw)) / el, 0.0, 2.5), gloss / max(inside, 1e-3));
			}
			RADIANCE = vec4(e * dir * under, inside);
		}
	} else {
		IRRADIANCE = vec4(art_ambient(wpos, nw) * light_gain * under, 1.0);
		if (inside > 0.0) {
			RADIANCE = art_reflect(wpos, nw, CAMERA_POSITION_WORLD);
		}
	}
}
