class_name ClothKernels
extends RefCounted
## The compute shaders of ClothSim. Kept as text: a .glsl resource cannot be imported without a rendering device (tests run headless).
##
## Places are in world axes, relative to the skeleton's origin of this frame. For every particle there is a target, where bones and shapes
## put it; the cloth swings about that. The target is the cloth's shape at rest under gravity, so gravity itself is left out: a body that
## falls freely pulls its targets down with 1 g and the cloth, with nothing holding it up any more, stays behind, as it should.

const BINDS := [
	"restrict readonly buffer B0 { vec4 stat[]; };",
	"restrict readonly buffer B1 { uint idx[]; };",
	"restrict readonly buffer B2 { vec4 shp[]; };",
	"restrict readonly buffer B3 { float tanc[]; };",
	"restrict readonly buffer B4 { vec4 fr[]; };",
	"restrict buffer B5 { vec4 T0[]; };",
	"restrict buffer B6 { vec4 T1[]; };",
	"restrict buffer B7 { vec4 TS[]; };",
	"restrict buffer B8 { vec4 XA[]; };",
	"restrict buffer B9 { vec4 XB[]; };",
	"restrict buffer B10 { vec4 XC[]; };",
	"restrict buffer B11 { vec4 V[]; };",
	"restrict buffer B12 { vec4 NX[]; };",
	"restrict buffer B13 { vec4 GP[]; };",
	"pos_tex",
	"nrm_tex",
]

## Which of them each kernel uses; the ones it only reads are declared so, which tells the engine what has to wait for what.
const USES := {
	"skin": [0, 1, 2, 4, 5, 6, 8, 11, 12],
	"lay": [0, 1, 4, 5, 6, 8, 9, 10, 11],
	"normals": [0, 1, 6, 8, 12, 13],
	"gap": [0, 1, 6, 11, 12, 13],
	"predict": [0, 4, 5, 6, 7, 8, 9, 11, 12],
	"solve": [0, 1, 4, 7, 9, 10],
	"final": [0, 1, 4, 5, 6, 7, 8, 10, 11, 12, 13],
	"mend": [0, 1, 6, 8, 10],
	"cover": [0, 1, 4, 7, 8, 9, 10, 12, 13],
	"out": [1, 3, 4, 9, 12, 14, 15],
}
const READS := {
	"skin": [],
	"lay": [],
	"normals": [6],
	"gap": [6, 12],
	"predict": [5, 6, 8, 12],
	"solve": [7],
	"final": [5, 6, 7, 10, 12, 13],
	"mend": [6],
	"cover": [7, 8, 12, 13],
	"out": [9, 12],
}

const COMMON := """
layout(push_constant, std430) uniform PC { ivec4 k; } pc;
#define F_DT fr[0].x
#define F_MODE int(fr[0].y)
#define F_H fr[0].w
#define F_SHIFT fr[1].xyz
#define F_APART_L fr[4].w
#define F_APART_R fr[5].w
#define F_LIFT_L fr[6].w
#define F_LIFT_R fr[7].w
#define F_SLIDE_L fr[1].w
#define F_SLIDE_R fr[3].w
#define BN 24
#define HANG_T 0.25      // so far up from its hem the shirt hangs over the trousers
"""

## Bones and shapes: where every particle would be.
const SKIN := """
void main() {
	uint i = gl_GlobalInvocationID.x;
	if (i >= NT) return;
	vec3 v = stat[i * 4u].xyz;
	for (uint s = idx[A_SS + i]; s < idx[A_SS + i + 1u]; s++) {
		vec4 d = shp[s];
		int k = int(d.w);
		v += d.xyz * fr[16 + k / 4][k % 4];
	}
	uint b = idx[A_BO + i];
	vec4 w = stat[i * 4u + 2u];
	vec4 r0 = vec4(0.0), r1 = vec4(0.0), r2 = vec4(0.0);
	// from a lifted thigh the sides and the back of the shirt hang no more, they hang from the hips: and the middle of its front when the thighs are apart
	float mid = i < NC ? stat[i * 4u + 1u].z : (i < NC + NF ? -1.0 - stat[i * 4u].w : 0.0), hip = 0.0;
	float free = i < NC + NF ? uintBitsToFloat(idx[A_FE + i]) : 0.0;
	// and the front of the shirt, which lies on a lifted thigh, slides along it: the cloth that is between chest and hem has to lie somewhere
	uint of = i < NC ? i : (i < NC + NF ? idx[A_FL + 3u * (i - NC)] & 65535u : NT);
	bool on = of < NC && stat[of * 4u + 3u].w > 1.5;
	vec3 slide = vec3(0.0);
	for (int j = 0; j < 4; j++) {
		uint o = (b >> (8 * j)) & 255u;
		float wj = w[j];
		if (o == B_THL || o == B_THR) {
			float k = (1.0 - max(mid, 0.0) * (o == B_THL ? F_APART_L : F_APART_R)) * (1.0 - min(free * (o == B_THL ? F_LIFT_L : F_LIFT_R), 1.0));
			hip += wj * (1.0 - k);
			wj *= k;
			if (on) {
				int m = BN + 3 * int(o);
				slide -= vec3(fr[m].y, fr[m + 1].y, fr[m + 2].y) * (wj * (o == B_THL ? F_SLIDE_L : F_SLIDE_R));
			}
		}
		int q = BN + 3 * int(on && o == B_HIPS ? B_SHIRT : o);
		r0 += wj * fr[q];
		r1 += wj * fr[q + 1];
		r2 += wj * fr[q + 2];
	}
	if (hip > 0.0) {
		int q = BN + 3 * int(on ? B_SHIRT : B_HIPS);
		r0 += hip * fr[q];
		r1 += hip * fr[q + 1];
		r2 += hip * fr[q + 2];
	}
	vec4 p = vec4(v, 1.0);
	vec3 t = vec3(dot(r0, p), dot(r1, p), dot(r2, p)) + slide;
	if (i >= NC) {
		vec3 n = stat[i * 4u + 1u].xyz;
		NX[NT + i] = vec4(normalize(vec3(dot(r0.xyz, n), dot(r1.xyz, n), dot(r2.xyz, n))), 0.0);
	}
	int mode = F_MODE;
	vec3 t0 = mode == 1 ? t : T1[i].xyz + F_SHIFT;
	T0[i] = vec4(t0, 0.0);
	T1[i] = vec4(t, 0.0);
	if (mode == 1) {
		XA[i] = vec4(t, 0.0);
		V[i] = vec4(0.0);
	} else if (mode == 2) {
		XA[i] = vec4(t0, 0.0);
		V[i] = vec4((t - t0) / F_DT, 0.0);
	} else {
		XA[i] = vec4(XA[i].xyz + F_SHIFT, XA[i].w);
	}
}
"""

## Where bones and shapes crumple the cloth in folds sharper than any it was cut with, or pull it longer than it was cut, or put the shirt
## into a thigh, it is put right before it is let go.
## k.x 0: the places as they came are kept (XB); 1: T1 to XC; 2: XC to T1; 3: folded hems go with it.
const LAY := """
#define FOLD 0.0025
#define LONG 1.12
void main() {
	uint i = gl_GlobalInvocationID.x;
	if (i >= NC + NF) return;
	if (pc.k.x == 0) {
		XB[i] = T1[i];
	} else if (pc.k.x == 3) {
		vec3 x = T1[i].xyz;
		if (i >= NC) for (uint k = 0u; k < 3u; k++) {
			uint e = idx[A_FL + 3u * (i - NC) + k], l = e & 65535u;
			x += (float(e >> 16) / 65535.0) * (T1[l].xyz - XB[l].xyz);
		}
		// (a hem that is folded in reads only cloth that nobody writes now)
		if (i >= NC) T1[i] = vec4(x, 0.0);
		if (F_MODE == 1) {
			T0[i] = vec4(x, 0.0);
			XA[i] = vec4(x, 0.0);
		} else if (F_MODE == 2) {
			V[i] = vec4((x - T0[i].xyz) / F_DT, 0.0);
		}
	} else if (i < NC) {
		vec3 p = pc.k.x == 1 ? T1[i].xyz : XC[i].xyz, a = vec3(0.0), b = vec3(0.0), o = stat[i * 4u].xyz;
		float n = 0.0, m = 0.0;
		// trousers from the hip up, and the body of the shirt; what is sewn to a waistband or a collar stays
		float g = stat[i * 4u + 3u].w, w = g < 0.5 ? smoothstep(0.70, 0.80, stat[i * 4u].y) : clamp((g - 1.0) * 2.0, 0.0, 1.0);
		if (w > 0.0 && stat[i * 4u].w > 0.0) {
			for (uint s = idx[A_NS + i]; s < idx[A_NS + i + 1u]; s++) {
				uint j = idx[A_NL + s], q = j & 0x7fffffffu;
				vec3 y = pc.k.x == 1 ? T1[q].xyz : XC[q].xyz, e = y - p;
				float l = length(e), l0 = LONG * length(stat[q * 4u].xyz - o);
				if (l > l0) {
					b += e * ((l - l0) / l);
					m += stat[q * 4u].w > 0.0 ? 1.0 : 0.5;
				}
				if (q != j) continue;
				a += y;
				n += 1.0;
			}
			if (n > 1.5) {
				vec3 lap = a / n - p;
				float l = length(lap), most = max(1.25 * uintBitsToFloat(idx[A_LP + i]), FOLD);
				if (l > most) p += lap * (w * 0.75 * (l - most) / l);
			}
			if (m > 0.0) p += b * (w * 0.6 / max(m, 1.5));
			// and the shirt lies on the thighs
			float hit = 0.0;
			if (g > 1.5 && pc.k.y > 0) p = limbs(i, p, p, 0.5, 11, hit);
		}
		if (pc.k.x == 1) XC[i] = vec4(p, 0.0); else T1[i] = vec4(p, 0.0);
	}
}
"""

## Normals of the targets (always) and of the cloth, from the triangles round each particle; hems go with the cloth they are folded from.
const NORMALS := """
void round_(uint i, out vec3 nx, out vec3 nt) {
	vec3 x = XA[i].xyz, t = T1[i].xyz;
	nx = vec3(0.0);
	nt = vec3(0.0);
	for (uint s = idx[A_TS + i]; s < idx[A_TS + i + 1u]; s++) {
		uint e = idx[A_TL + s];
		uint a = e & 65535u, b = e >> 16;
		nx += cross(XA[a].xyz - x, XA[b].xyz - x);
		if (pc.k.x == 0) nt += cross(T1[a].xyz - t, T1[b].xyz - t);
	}
	// (those of the targets are known the second time)
	nt = pc.k.x == 0 ? nt / max(length(nt), 1e-12) : NX[NT + i].xyz;
	float l = length(nx);
	nx = l > 1e-9 ? nx / l : nt;
}
vec3 turn(vec3 a, vec3 b, vec3 v) {
	// the shortest turn from a to b, applied to v
	vec3 c = cross(a, b);
	float d = dot(a, b);
	if (d < -0.95) return v;
	return v * d + cross(c, v) + c * dot(c, v) / (1.0 + d);
}
void main() {
	uint i = gl_GlobalInvocationID.x, hems = pc.k.x == 1 ? NF : 0u;
	if (i >= NC + hems) {
		// the places spread over the garments, in bunches: a ball round each, so that most of them need not be looked at one by one
		uint c = i - NC - hems;
		if (c >= 2u * BUNCHES) return;
		uint a = idx[A_CF + c], b = idx[A_CF + c + 1u];
		vec3 m = vec3(0.0);
		for (uint s = a; s < b; s++) m += pc.k.x == 1 ? XA[idx[A_CM + s] >> 10].xyz : T1[idx[A_CM + s] >> 10].xyz;
		m /= float(b - a);
		float r = 0.0;
		for (uint s = a; s < b; s++) {
			vec3 e = (pc.k.x == 1 ? XA[idx[A_CM + s] >> 10].xyz : T1[idx[A_CM + s] >> 10].xyz) - m;
			r = max(r, dot(e, e));
		}
		GP[NC + c] = vec4(m, sqrt(r));
		return;
	}
	vec3 nx, nt;
	if (i < NC) {
		round_(i, nx, nt);
		NX[i] = vec4(nx, 0.0);
		if (pc.k.x == 0) NX[NT + i] = vec4(nt, 0.0);
	} else if (pc.k.x == 1) {
		// a hem is folded from the triangle it lies on, and stays a little inside of it
		vec3 x = vec3(0.0), n = vec3(0.0), m = vec3(0.0);
		for (uint k = 0u; k < 3u; k++) {
			uint e = idx[A_FL + 3u * (i - NC) + k];
			float w = float(e >> 16) / 65535.0;
			if (w <= 0.0) continue;
			uint l = e & 65535u;
			round_(l, nx, nt);
			x += w * (XA[l].xyz + turn(nt, nx, T1[i].xyz - T1[l].xyz));
			n += w * turn(nt, nx, NX[NT + i].xyz);
			m += w * nx;
		}
		XA[i] = vec4(x - m * stat[i * 4u + 3u].x, 0.0);
		NX[i] = vec4(normalize(n), 0.0);
	}
}
"""

## How far every target stands off what is under it, and which way that faces.
const GAP := """
float under(uint i, vec3 t, vec3 nt) {
	// the trousers under the shirt's lower part, which are never the same ones for long: which bit of them, and how far out of it the target is
	if (stat[i * 4u + 3u].w < 1.5 || uintBitsToFloat(idx[A_DE + i]) > HANG_T) return -1.0;
	int l = place(t, nt, BUNCHES, 0.1);
	return sheet(t, nt, l, 0.1) ? float(l - int(LEAD_S)) + clamp(sd * 5.0 + 0.5, 0.0, 0.999) : -1.0;
}
void main() {
	uint i = gl_GlobalInvocationID.x;
	if (i >= NC) return;
	vec3 t = T1[i].xyz, nt = NX[NT + i].xyz, nc = vec3(0.0);
	float sw = 0.0, sd = 0.0;
	for (uint s = idx[A_CS + i]; s < idx[A_CS + i + 1u]; s++) {
		uint j = idx[A_CL + s];
		vec3 n = NX[NT + j].xyz;
		float ag = dot(nt, n);
		if (ag <= 0.15) continue;
		vec3 e = t - T1[j].xyz;
		float w = ag / (dot(e, e) + 3.6e-5);
		w *= w;
		sw += w;
		sd += w * dot(e, n);
		nc += w * n;
	}
	float l = length(nc);
	GP[i] = sw > 0.0 && l > 0.0 ? vec4(nc / l, sd / sw) : vec4(nt, 9.0);
	V[i].w = under(i, t, nt);
}
"""

## Out of the cores of the limbs: legs in the trousers, arms in the sleeves, arms that lie on the shirt, thighs under it, legs beside a sleeve.
const LIMBS := """
vec3 limbs(uint i, vec3 x, vec3 t, float push, int skip, inout float hit) {
	for (uint rec = idx[A_RS + i]; rec < idx[A_RS + i + 1u]; rec++) {
		uint cw = idx[A_RL + rec], kind = cw >> 28, wn = (cw >> 16) & 4095u;
		cw &= 65535u;
		if (((int(fr[9].z) | skip) & (1 << kind)) != 0) continue;
		if (kind == 1u) {
			// arms lie on the shirt: cloth they reach stays between them and the trunk, from whose line inwards and outwards are told
			vec3 o0 = vec3(0.0), ax = vec3(0.0, 1.0, 0.0);
			float best = 1e9;
			for (uint k = 0u; k < 4u; k++) {
				vec3 a = CORE(TRK + k), ab = CORE(TRK + k + 1u) - a;
				vec3 p = a + ab * clamp(dot(x - a, ab) / max(dot(ab, ab), 1e-9), 0.0, 1.0);
				float m = dot(x - p, x - p);
				if (m < best) { best = m; o0 = p; ax = normalize(ab); }
			}
			for (uint k = 0u; k < wn; k++) {
				uint e = idx[A_SG + cw + k];
				uint ia = e & 32767u, ib = e >> 16;
				vec3 pa = CORE(ia), ab = CORE(ib) - pa;
				float u = clamp(dot(x - pa, ab) / max(dot(ab, ab), 1e-9), 0.0, 1.0);
				vec3 c = pa + ab * u, q = x - c, w = c - o0;
				float r1 = mix(stat[ia * 4u + 3u].x, stat[ib * 4u + 3u].x, u) + 0.003;
				w -= ax * dot(w, ax);
				float sc = length(w);
				if (sc < 0.07) continue;
				w /= sc;
				float s1 = dot(q, w);
				q -= w * s1;
				float m = length(q);
				// behind the arm, and in a wedge on either side of it, so that there is one way only for the cloth to lie
				float face = m < 0.8 * r1 ? -sqrt(r1 * r1 - m * m) : -0.6 * r1 + (m - 0.8 * r1) * 1.333;
				// (an arm that is in the trunk is seen as far as it sticks out: the shirt does not go in after it)
				vec3 z = t - o0;
				z -= ax * dot(z, ax);
				if (s1 > face && face < 0.12) x += w * ((face - s1) * push * (1.0 - smoothstep(0.11, 0.17, length(z) - sc + r1)));
			}
			continue;
		}
		// the cores of the limbs. A soft one gives way where the target itself is inside it; a hard one does not
		for (uint k = 0u; k < wn; k++) {
			uint e = idx[A_SG + cw + k];
			uint ia = e & 32767u, ib = e >> 16;
			vec3 pa = CORE(ia), ab = CORE(ib) - pa;
			float inv = 1.0 / max(dot(ab, ab), 1e-9);
			float u = clamp(dot(x - pa, ab) * inv, 0.0, 1.0);
			vec3 c = pa + ab * u, q = x - c, o;
			float r1;
			if (kind == 2u) {
				// the lap: with the hip bent the shirt lies on the thigh, and out of it is where it was cut to be: what hangs from the thigh turned
				// with that, what has let go of it with the hips
				r1 = mix(stat[ia * 4u + 3u].y, stat[ib * 4u + 3u].y, u);
				vec3 a1 = ab * sqrt(inv), tk = normalize(CORE(TRK + 3u) - CORE(TRK));
				float lap = smoothstep(-0.8, -0.35, dot(a1, tk));
				float lo = length(t - pa - a1 * dot(t - pa, a1)), front = smoothstep(-0.10, -0.04, stat[i * 4u].z);
				r1 = lap * mix(min(r1, lo - 0.001), r1, front);
				bool left = stat[ia * 4u].x > 0.0;
				vec3 b0 = stat[ib * 4u].xyz - stat[ia * 4u].xyz, e0 = stat[i * 4u].xyz - mix(stat[ia * 4u].xyz, stat[ib * 4u].xyz, u);
				e0 -= b0 * (dot(e0, b0) / max(dot(b0, b0), 1e-9));
				int m = BN + 3 * int(left ? B_THL : B_THR), h = BN + 3 * int(B_SHIRT);
				float go = min(uintBitsToFloat(idx[A_FE + i]) * (left ? F_LIFT_L : F_LIFT_R), 1.0);
				o = vec3(dot(mix(fr[m].xyz, fr[h].xyz, go), e0), dot(mix(fr[m + 1].xyz, fr[h + 1].xyz, go), e0), dot(mix(fr[m + 2].xyz, fr[h + 2].xyz, go), e0));
				o = normalize(o - a1 * dot(o, a1) + vec3(1e-6));
				// what is above the hip lies between the thigh and the trunk
				float above = smoothstep(0.88, 1.04, stat[i * 4u].y);
				if (above > 0.0) o = normalize(mix(o, normalize(tk - a1 * dot(tk, a1) + vec3(1e-6)), above));
				// (what hangs between thighs that are apart is pushed there, not up)
				float mf = min(stat[i * 4u + 1u].z * (left ? F_APART_L : F_APART_R) * 1.4, 1.0);
				if (mf > 0.0) {
					vec3 in_ = CORE(LEG_R) - CORE(LEG_L);
					if (!left) in_ = -in_;
					o = normalize(mix(o, normalize(in_ - a1 * dot(in_, a1)), mf));
				}
			} else if (kind == 3u) {
				// a leg beside a sleeve: out of its trousers, towards the arm
				r1 = mix(stat[ia * 4u + 3u].y, stat[ib * 4u + 3u].y, u) + 0.004;
				uint a0 = stat[i * 4u].x > 0.0 ? ARM_L : ARM_R;
				vec3 sa = CORE(a0), sb = CORE(a0 + 4u) - sa;
				o = sa + sb * clamp(dot(c - sa, sb) / max(dot(sb, sb), 1e-9), 0.0, 1.0) - c;
				float lo = length(o);
				o /= max(lo, 1e-6);
				if (lo < 0.02) r1 = 0.0;
			} else {
				r1 = mix(stat[ia * 4u + 3u].x, stat[ib * 4u + 3u].x, u);
				o = t - pa - ab * clamp(dot(t - pa, ab) * inv, 0.0, 1.0);
				float lo = length(o);
				if ((e & 32768u) == 0u) r1 = min(r1, lo - 0.001);
				o /= max(lo, 1e-6);
			}
			if (r1 <= 0.0 || dot(q, q) >= r1 * r1) continue;
			q += o * ((kind == 2u ? 0.5 : 0.15) * r1);
			float s1 = dot(q, o);
			if (s1 < 0.0) q -= o * s1;
			x = mix(x, c + q * (r1 / max(length(q), 1e-6)), push);
			hit = 1.0;
		}
	}
	return x;
}
"""

const PREDICT := """
float hash(ivec3 p) {
	p &= 255;
	uint h = uint(p.x) * 1597334677u ^ uint(p.y) * 3812015801u ^ uint(p.z) * 2798796415u;
	h = (h ^ (h >> 15)) * 2246822519u;
	h ^= h >> 13;
	return float(h & 65535u) / 32767.5 - 1.0;
}
float noise(vec3 p) {
	vec3 f = floor(p);
	ivec3 q = ivec3(f);
	vec3 w = p - f;
	w = w * w * w * (w * (w * 6.0 - 15.0) + 10.0);
	float a = mix(mix(mix(hash(q), hash(q + ivec3(1, 0, 0)), w.x), mix(hash(q + ivec3(0, 1, 0)), hash(q + ivec3(1, 1, 0)), w.x), w.y),
		mix(mix(hash(q + ivec3(0, 0, 1)), hash(q + ivec3(1, 0, 1)), w.x), mix(hash(q + ivec3(0, 1, 1)), hash(q + ivec3(1, 1, 1)), w.x), w.y), w.z);
	return a;
}
// what the air does to cloth whose outside faces the wind with cosine c: pressed on in front, drawn off at the sides, less so behind
// (there the same low pressure is inside, through the open hem)
float press(float c) {
	return c > 0.0 ? 0.42 - 1.32 * c * sqrt(c) : 0.42 + 0.25 * c;
}
void main() {
	uint i = gl_GlobalInvocationID.x;
	if (i >= NT) return;
	float s = float(pc.k.x + 1) / float(pc.k.y);
	vec3 t0 = T0[i].xyz, t1 = T1[i].xyz;
	vec3 ts = mix(t0, t1, s);
	TS[i] = vec4(ts, 0.0);
	if (i >= NC) return;
	float L = stat[i * 4u].w;
	if (L <= 0.0) {
		XB[i] = vec4(ts, 0.0);
		V[i] = vec4((t1 - t0) / F_DT, 0.0);
		return;
	}
	float h = F_H;
	vec4 par = stat[i * 4u + 3u];
	vec3 vt = (t1 - t0) / F_DT;
	vec3 x = XA[i].xyz, v = V[i].xyz;
	vec3 n = NX[i].xyz;
	// air
	vec3 u = fr[3].xyz - v;
	float U2 = dot(u, u);
	float U = sqrt(U2);
	vec3 a = vec3(0.0);
	float q = par.y * U2;
	if (U > 0.05) {
		float c = -dot(n, u) / U;
		float lee = smoothstep(0.55, -0.1, c);
		vec3 p = x - mix(fr[4].xyz, fr[5].xyz, s);
		float tb = noise(p * 3.0) + 0.6 * noise(p * 6.0 + 17.0) + 0.5 * noise(p * 13.0 + 41.0);
		a = n * (q * fr[2].x * (press(c) + fr[2].y * tb * lee));
		// skin friction of the air
		a += (u - n * dot(u, n)) * (0.02 * par.y * U);
	}
	a += par.w > 0.5 ? fr[6].xyz : fr[7].xyz;
	v = vt + (v - vt) * exp(-par.z * h);
	v += a * h;
	vec3 dv = v - vt;
	float m = length(dv);
	if (m > 7.0) v = vt + dv * (7.0 / m);
	x += v * h;
	vec3 d = x - ts;
	float r = length(d) / L;
	float k = par.x * (1.0 + 4.0 * r * r * r * r) + fr[2].z * q / L;
	XB[i] = vec4(ts + d / (1.0 + k * h * h), XA[i].w);
}
"""

## Cloth resists being stretched, much less being pushed together, and bending: from XB to XC, and once more.
## With FINAL: then the limits (tether, leash, body), the new place and the new velocity.
const SOLVE := """
#define CURE 0.012    // how far a target that is itself inside something is put right
#define HANG 0.50     // how far out of the way it hangs a hem may swing (the cosine of it)
#define UPMOST 0.22   // of its leash
#define OUTMOST 0.42
#define PUSH 0.6      // how much of the way out of a limb's core is gone in one step: the rest of the cloth has a say
#define SHUT 0.55     // cloth with so much of its length left, or less, is folded up: it keeps its shape (STIFF) and swings by so much (FOLDED) of
#define OPEN 0.92     // its leash; with so much or more it is free
#define STIFF 0.85
#define FOLDED 0.25
#ifdef FINAL
vec3 at(uint j) { return XC[j].xyz; }
float touch(uint j) { return XC[j].w; }
#else
vec3 at(uint j) { return XB[j].xyz; }
float touch(uint j) { return XB[j].w; }
#endif
// how much of its length the cloth has left here where its target puts it: folded cloth has no room to swing
float left = 1.0;
vec3 relax(uint i, vec3 x, vec3 t) {
	float g = stat[i * 4u + 3u].w;
	float kc = g > 0.5 ? fr[8].x : fr[9].x, bend = g > 0.5 ? fr[8].y : fr[9].y;
	// cloth that lies on something lies smoothly, and a hem is sewn double
	bend = max(bend * stat[i * 4u + 1u].y, fr[8].w * touch(i));
	vec3 acc = vec3(0.0), lap = vec3(0.0);
	float ws = 0.0, wl = 0.0, now = 0.0, cut = 0.0;
	for (uint s = idx[A_NS + i]; s < idx[A_NS + i + 1u]; s++) {
		uint j = idx[A_NL + s];
		bool soft = (j >> 31) != 0u;
		j &= 0x7fffffffu;
		vec3 d = at(j) - x, e = TS[j].xyz - t;
		float l = length(d), l0 = length(e);
		float c = l - l0;
		float w = c > 0.0 ? 1.0 : kc;
		float share = stat[j * 4u].w <= 0.0 ? 1.0 : 0.5;
		acc += d * (w * share * c / max(l, 1e-6));
		ws += w;
		if (!soft) {
			lap += d - e;
			wl += 1.0;
			now += l0;
			cut += length(stat[j * 4u].xyz - stat[i * 4u].xyz);
		}
	}
	left = smoothstep(SHUT, OPEN, now / max(cut, 1e-6));
	bend = max(bend, STIFF * (1.0 - left));
	x += acc * (fr[8].z / max(ws, 1.0));
	if (wl > 0.0) x += lap * (bend / wl);
	return x;
}
void main() {
	uint i = gl_GlobalInvocationID.x;
	if (i >= NC) return;
	vec3 t = TS[i].xyz;
	float L = stat[i * 4u].w;
	vec3 x = at(i);
	if (L > 0.0) x = relax(i, x, t);
#ifndef FINAL
	XC[i] = vec4(x, touch(i));
#else
	if (L <= 0.0) {
		XA[i] = vec4(t, 0.0);
		return;
	}
	float h = F_H;
	vec3 old = XA[i].xyz;
	// no further from where it hangs than it is long
	int an = int(idx[A_LK + i]);
	if (an >= 0) {
		vec3 d = x - at(uint(an)), e = t - TS[an].xyz;
		float l = length(d), le = length(e), m = le * 1.006 + 0.0015;
		if (l > m) x -= d * ((l - m) / l);
		// ... and it does not turn up over itself, whatever the air does
		if (le > 0.03) {
			float c = dot(x - at(uint(an)), e) / le;
			if (c < le * HANG) x += e * ((le * HANG - c) * 0.5 / le);
		}
	}
	// leash
	vec3 d = x - t;
	float r = length(d);
	L *= mix(FOLDED, 1.0, left);
	if (r > L) x = t + d * (L / r);
	// a hem is heavy: the body of the shirt swings to the side, less out from it and hardly up along the trunk
	float body = stat[i * 4u + 3u].w - 1.0;
	if (body > 0.0) {
		vec3 tk = normalize(TS[TRK + 2u].xyz - TS[TRK].xyz);
		float up = dot(x - t, tk) - UPMOST * L, off = dot(x - t, NX[NT + i].xyz) - OUTMOST * L;
		if (up > 0.0) x -= tk * (up * body);
		if (off > 0.0) x -= NX[NT + i].xyz * (off * body);
	}
	float hit = 0.0;
	// what is behind its target: a ball, so that sliding round is free
	vec4 gp = GP[i];
	if (gp.w < 1.0) {
		d = x - t;
		float dn = dot(d, gp.xyz);
		float lim = max(stat[i * 4u + 1u].w - gp.w, -0.2) - max(dot(d, d) - dn * dn, 0.0) * stat[i * 4u + 1u].x;
		lim = min(lim, CURE);
		if (dn < lim) {
			x += gp.xyz * (lim - dn);
			hit = 1.0;
		}
	}
	vec3 nt = NX[NT + i].xyz;
	x = limbs(i, x, t, PUSH, 0, hit);
	d = x - t;
	r = length(d);
	if (r > L + 0.025) x = t + d * ((L + 0.025) / r);
	// the trousers the shirt's lower part hangs over
	float un = V[i].w;
	if (un >= 0.0 && sheet(x, nt, int(LEAD_S) + int(un), 0.1)) {
		float deep = min(min(0.006, (fract(un) - 0.5) * 0.2 + 0.030) - sd, 0.010);
		if (deep > 0.0 && sd > -0.06 && dm - sd * sd < 4e-4) {
			x += nc * deep;
			hit = 1.0;
		}
	}
	// body
	float sw = 0.0, sd = 0.0, dm = 9.0;
	vec3 nc = vec3(0.0);
	for (uint s = idx[A_CS + i]; s < idx[A_CS + i + 1u]; s++) {
		uint j = idx[A_CL + s];
		vec3 n = NX[NT + j].xyz;
		float ag = dot(nt, n);
		if (ag <= 0.15) continue;
		vec3 e = x - (j < NC ? at(j) : TS[j].xyz);
		float d2 = dot(e, e);
		float w = ag / (d2 + 3.6e-5);
		w *= w;
		sw += w;
		sd += w * dot(e, n);
		nc += w * n;
		dm = min(dm, d2);
	}
	if (sw > 0.0 && dm < 1.6e-3) {
		sd /= sw;
		float deep = min(stat[i * 4u + 1u].w, gp.w + CURE) - sd;
		if (deep > 0.0 && sd > -0.028) {
			x += normalize(nc) * deep;
			hit = 1.0;
		}
	}
	d = x - t;
	r = length(d);
	if (r > L + 0.028) x = t + d * ((L + 0.028) / r);
	// the sole: a hem does not go under the shoe
	if (stat[i * 4u + 3u].w < 0.5 && stat[i * 4u].y < 0.40) {
		vec4 pl = stat[i * 4u].x > 0.0 ? fr[10] : fr[11];
		float lim = min(0.004, dot(t, pl.xyz) - pl.w);
		float z = dot(x, pl.xyz) - pl.w;
		if (z < lim) x += pl.xyz * (lim - z);
	}
	if (fr[12].w > -900.0) {
		float lim = min(0.004, dot(t, fr[12].xyz) - fr[12].w);
		float z = dot(x, fr[12].xyz) - fr[12].w;
		if (z < lim) x += fr[12].xyz * (lim - z);
	}
	if (hit > 0.0) {
		// rubbing on what it lies on: goes along with it
		vec3 go = (x - old) - (t - mix(T0[i].xyz, T1[i].xyz, float(pc.k.x) / float(pc.k.y)));
		x -= go * 0.25;
	}
	XA[i] = vec4(x, max(hit, touch(i) - h * 12.0));
	V[i] = vec4((x - old) / h, un);
#endif
}
"""

## Once a frame: single points that were pushed out of line by what they touch are drawn back among their neighbours, as far as
## no cloth folds (a sharp fold stands off the middle of its neighbours by half an edge at most) unless the target has it so.
const MEND := """
#define SPIKE 0.008
void main() {
	uint i = gl_GlobalInvocationID.x;
	if (i >= NC) return;
	if (pc.k.x == 1) {
		XA[i] = XC[i];
		return;
	}
	vec4 p = XA[i];
	if (stat[i * 4u].w > 0.0) {
		vec3 x = vec3(0.0), t = vec3(0.0);
		float n = 0.0;
		for (uint s = idx[A_NS + i]; s < idx[A_NS + i + 1u]; s++) {
			uint j = idx[A_NL + s];
			if ((j >> 31) != 0u) continue;
			x += XA[j].xyz;
			t += T1[j].xyz;
			n += 1.0;
		}
		if (n > 0.0) {
			vec3 lap = x / n - p.xyz;
			float l = length(lap), most = max(length(t / n - T1[i].xyz), SPIKE);
			if (l > most) p.xyz += lap * (0.8 * (l - most) / l);
		}
	}
	XC[i] = p;
}
"""

## Garments as sheets: the cloth of one, seen from a point of the other.
const SHEET := """
vec3 nc;
float sd, de, dm;
int place(vec3 p, vec3 n, uint bunch, float same) {
	// the nearest of the places spread over a garment that faces the same way
	uint near = 0u, c = 0u;
	float least = 1e9;
	for (uint k = 0u; k < BUNCHES; k++) {
		vec4 b = GP[NC + bunch + k];
		vec3 e = p - b.xyz;
		float r = b.w + 0.0949, d = dot(e, e);
		if (d >= r * r) continue;
		near |= 1u << k;
		if (d < least) {
			least = d;
			c = k;
		}
	}
	// (the nearest bunch first: most of the others are then too far off)
	float best = 0.0090;
	int k = -1;
	for (bool first = true; near != 0u; first = false) {
		if (!first) c = uint(findLSB(near));
		near &= ~(1u << c);
		if (!first) {
			vec4 b = GP[NC + bunch + c];
			vec3 e = p - b.xyz;
			float r = b.w + sqrt(best) + 1e-4;
			if (dot(e, e) > r * r) continue;
		}
		for (uint s = idx[A_CF + bunch + c]; s < idx[A_CF + bunch + c + 1u]; s++) {
			uint m = idx[A_CM + s], j = m >> 10;
			vec3 e = p - AT(j);
			float d2 = dot(e, e);
			if (d2 < best && dot(n, OF(j)) > same) {
				best = d2;
				k = int(m & 1023u);
			}
		}
	}
	return k;
}
bool sheet(vec3 p, vec3 n, int l, float same) {
	// the cloth round that place, as a sheet: which way it faces, how far p is out of it, how far from the hem that is
	if (l < 0) return false;
	float sw = 0.0;
	nc = vec3(0.0);
	sd = 0.0;
	de = 0.0;
	dm = 9.0;
	for (uint s = idx[A_PS + uint(l)]; s < idx[A_PS + uint(l) + 1u]; s++) {
		uint j = idx[A_PL + s];
		vec3 m = OF(j);
		float ag = dot(n, m);
		if (ag <= same) continue;
		vec3 e = p - AT(j);
		float d2 = dot(e, e), w = max(ag, 0.3) / (d2 + 6e-5);
		w *= w;
		sw += w;
		sd += w * dot(e, m);
		nc += w * m;
		de += w * uintBitsToFloat(idx[A_DE + j]);
		dm = min(dm, d2);
	}
	if (sw <= 0.0) return false;
	sd /= sw;
	de /= sw;
	nc = normalize(nc);
	return true;
}
"""

## What is drawn, and nothing of it goes back into the movement: what the shirt covers of the trousers lies under it, and no limb is outside
## its trouser leg or sleeve; where the shirt's hem is in the trousers it is drawn as if it were on them (w: how much nearer the camera).
## k.x 0: how far each bit of cloth is moved for that (XB); 1: smoothed (k.z 0: XB to XC, 1: XC to XB); 2: where everything is drawn (XC to XB).
const COVER := """
#define TUCK 0.006       // so far under the shirt
#define IN 0.018         // and moved in no further than that
#define ON 0.006         // so far over the trousers
#define SINK 0.045       // what is covered is drawn up to so much further away
void main() {
	uint i = gl_GlobalInvocationID.x;
	if (pc.k.x == 0) {
		if (i >= NC) return;
		vec3 x = XA[i].xyz, n = NX[i].xyz, D = vec3(0.0);
		float g = stat[i * 4u + 3u].w, y = stat[i * 4u].y, up = 0.0;
		if (g < 0.5 && y < 0.84 && (pc.k.y & (stat[i * 4u].x > 0.0 ? 4 : 8)) != 0) {
			// a knee that is in his chest is not seen at his back: what is in the trunk lies within the front of it
			vec3 c0 = TS[TRK + 3u].xyz, c1 = TS[TRK + 4u].xyz - c0;
			float lc = length(c1), al = dot(x - c0, c1) / (lc * lc), u = clamp(al, 0.0, 1.0);
			vec3 ax = c1 / lc, q = x - c0 - c1 * u, la = mix(TS[LEG_L].xyz - TS[LEG_R].xyz, TS[ARM_L].xyz - TS[ARM_R].xyz, 0.4 + 0.6 * u);
			la = normalize(la - ax * dot(la, ax));
			vec3 f = cross(la, ax);
			float l = abs(dot(q, la)), z = dot(q, f), r = l / 0.19, front = mix(0.12, 0.06, u) * sqrt(max(1.0 - r * r, 0.0));
			float w = (1.0 - smoothstep(0.15, 0.19, l)) * (1.0 - smoothstep(0.0, 0.06, abs(al - u) * lc)) * smoothstep(-0.40, -0.30, z);
			if (z < front && w > 0.0) {
				D = f * ((front - z) * w);
				up = -SINK * w;
			}
		} else if (g < 0.5 && y > 0.54 && (pc.k.y & 1) != 0) {
			// (its waist is never outside, whichever way a crumpled bit of it faces)
			float same = mix(0.1, -2.0, step(0.89, y)), far = mix(0.0, 0.02, smoothstep(0.80, 0.92, y));
			if (sheet(x, n, place(x, n, 0u, same), same)) {
				// (a thigh that is far out of the shirt's side is beside it, not under it)
				float w = (1.0 - smoothstep(0.045 + far, 0.075 + far, sd)) * (1.0 - smoothstep(0.010, 0.030, sqrt(max(dm - sd * sd, 0.0))));
				D = -nc * (w * clamp(sd + TUCK, 0.0, IN));
				up = -w * smoothstep(-0.030, -0.005, sd) * clamp(sd + 0.03, 0.02, SINK);
			}
		} else if (g > 1.5 && (pc.k.y & 2) != 0) {
			// an arm that presses on the shirt is on it, not in it
			float hit = 0.0;
			D = limbs(i, x, TS[i].xyz, 1.0, 13, hit) - x;
			float l = length(D);
			if (l > 0.05) D *= 0.05 / l;
			x += D;
			float dh = uintBitsToFloat(idx[A_DE + i]);
			if (dh < 0.09 && sheet(x, n, place(x, n, BUNCHES, 0.1), 0.1))
				up = smoothstep(0.09, 0.06, dh) * smoothstep(-0.085, -0.065, sd) * clamp(ON - sd, 0.0, 0.07);
		}
		if ((pc.k.y & 2) != 0 && ((g < 0.5 && y < 0.54) || (g > 0.5 && g < 1.6))) {
			float hit = 0.0;
			vec3 q = limbs(i, x, TS[i].xyz, 1.0, 0, hit);
			float sw = 0.0, s1 = 0.0, d1 = 9.0;
			vec3 n1 = vec3(0.0);
			for (uint s = idx[A_CS + i]; s < idx[A_CS + i + 1u]; s++) {
				uint j = idx[A_CL + s];
				vec3 m = NX[NT + j].xyz;
				float ag = dot(NX[NT + i].xyz, m);
				if (j < NC || ag <= 0.15) continue;
				vec3 e = q - TS[j].xyz;
				float d2 = dot(e, e), w = ag / (d2 + 3.6e-5);
				w *= w;
				sw += w;
				s1 += w * dot(e, m);
				n1 += w * m;
				d1 = min(d1, d2);
			}
			if (sw > 0.0 && d1 < 1.6e-3) {
				s1 /= sw;
				float deep = (g < 0.5 && y < 0.36 ? 0.0015 : min(stat[i * 4u + 1u].w, 0.0015)) - s1;
				if (deep > 0.0 && s1 > -0.04) q += normalize(n1) * deep;
			}
			D += q - x;
			// where a sleeve is in the trousers still, it is drawn as if it were on them
			if (g > 0.5 && sheet(q, n, place(q, n, BUNCHES, 0.1), 0.1)) up = smoothstep(-0.060, -0.040, sd) * clamp(ON - sd, 0.0, 0.05);
		}
		XB[i] = vec4(D, up);
	} else if (pc.k.x == 1) {
		if (i >= NC) return;
		vec4 d = pc.k.z == 0 ? XB[i] : XC[i], a = vec4(0.0);
		float c = 0.0, m = 0.0;
		for (uint s = idx[A_NS + i]; s < idx[A_NS + i + 1u]; s++) {
			uint j = idx[A_NL + s];
			if ((j >> 31) != 0u) continue;
			vec4 e = pc.k.z == 0 ? XB[j] : XC[j];
			a += e;
			m = max(m, e.w);
			c += 1.0;
		}
		if (c > 0.0) {
			a /= c;
			// what is moved less than its neighbours goes half of the way with them
			if (dot(a.xyz, a.xyz) > dot(d.xyz, d.xyz)) d.xyz += (a.xyz - d.xyz) * 0.5;
			if (abs(a.w) > abs(d.w)) d.w += (a.w - d.w) * 0.5;
			if (m > 0.0) d.w = max(d.w, 0.7 * m);
		}
		if (pc.k.z == 0) XC[i] = d; else XB[i] = d;
	} else {
		if (i >= NC + NF) return;
		vec4 x = vec4(XA[i].xyz, 0.0);
		if (i < NC) x += XC[i];
		else for (uint k = 0u; k < 3u; k++) {
			uint e = idx[A_FL + 3u * (i - NC) + k];
			x += (float(e >> 16) / 65535.0) * XC[e & 65535u];
		}
		XB[i] = x;
	}
}
"""

## For the vertex shader: place, normal and tangent of every vertex, in the skeleton's own space, in the engine's vertex order.
const OUT := """
vec2 oct(vec3 n) {
	n /= abs(n.x) + abs(n.y) + abs(n.z);
	vec2 s = vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
	return n.z >= 0.0 ? n.xy : (1.0 - abs(n.yx)) * s;
}
void main() {
	uint i = gl_GlobalInvocationID.x;
	if (i >= NR) return;
	if (i == 0u) {
		imageStore(pos_tex, ivec2(0, 0), vec4(fr[13].xyz, float(pc.k.x)));
		imageStore(pos_tex, ivec2(1, 0), vec4(fr[14].xyz, 1.0));
	}
	uint m = idx[A_VM + i];
	uint p = m & 0x7fffffffu;
	vec4 x = XB[p];
	vec3 n = NX[p].xyz, u = vec3(0.0);
	for (uint s = idx[A_GS + i]; s < idx[A_GS + i + 1u]; s++) u += XB[idx[A_GL + s]].xyz * tanc[s];
	u -= n * dot(u, n);
	float l = length(u);
	u = l > 1e-9 ? u / l : normalize(cross(n, vec3(0.31, 0.8, 0.52)));
	mat3 back = mat3(fr[20].xyz, fr[21].xyz, fr[22].xyz);
	ivec2 at = ivec2(int(i % TW), 1 + pc.k.x * int(ROWS) + int(i / TW));
	imageStore(pos_tex, at, vec4(back * x.xyz, ((m >> 31) != 0u ? -1.0 : 1.0) * (1.0 + x.w)));
	imageStore(nrm_tex, at, vec4(oct(back * n), oct(back * u)));
}
"""


static func source(kernel: String, head: Dictionary) -> String:
	var d := "#version 450\nlayout(local_size_x = 64) in;\n"
	for k: int in USES[kernel]:
		if k < 14:
			var b: String = BINDS[k]
			if k in READS[kernel]:
				b = b.replace("restrict buffer", "restrict readonly buffer")
			d += "layout(set = 0, binding = %d, std430) %s\n" % [k, b]
		else:
			d += "layout(set = 0, binding = %d, rgba32f) uniform restrict writeonly image2D %s;\n" % [k, BINDS[k]]
	for k: String in COUNTS:
		d += "#define %s %du\n" % [k, int(head[COUNTS[k]])]
	for k: String in TABLES:
		d += "#define %s %du\n" % [k, int(head.idx_at[TABLES[k]])]
	d += "#define TW %du\n#define ROWS %du\n#define BUNCHES %du\n" % [ClothSim.TW, ClothSim.rows(int(head.render)), ClothSim.BUNCHES]
	if kernel == "final":
		d += "#define FINAL\n"
	var body: String = {"skin": SKIN, "lay": "#define CORE(j) T1[j].xyz\n" + LIMBS + LAY, "normals": NORMALS, "gap": "#define AT(j) T1[j].xyz\n#define OF(j) NX[NT + j].xyz\n" + SHEET + GAP, "predict": PREDICT, "solve": SOLVE, "final": "#define CORE(j) TS[j].xyz\n#define AT(j) XC[j].xyz\n#define OF(j) NX[NT + j].xyz\n" + LIMBS + SHEET + SOLVE, "mend": MEND, "cover": "#define CORE(j) TS[j].xyz\n#define AT(j) XA[j].xyz\n#define OF(j) NX[j].xyz\n" + LIMBS + SHEET + COVER, "out": OUT}[kernel]
	return d + COMMON + body


const COUNTS := {"NC": "cloth", "NF": "follow", "NT": "all", "NR": "render", "TRK": "trunk", "LEAD_S": "lead_s", "LEAD_T": "lead_t", "ARM_L": "arm_l", "ARM_R": "arm_r", "LEG_L": "leg_l", "LEG_R": "leg_r", "B_HIPS": "b_hips", "B_SHIRT": "b_shirt", "B_THL": "b_thl", "B_THR": "b_thr"}
const TABLES := {"A_BO": "bones", "A_LK": "link", "A_NS": "ns", "A_NL": "nl", "A_TS": "ts", "A_TL": "tl", "A_CS": "cs", "A_CL": "cl", "A_RS": "rs", "A_RL": "rl", "A_SG": "sg", "A_FL": "fl", "A_SS": "ss", "A_VM": "vm", "A_GS": "gs", "A_GL": "gl", "A_DE": "de", "A_LD": "ld", "A_PS": "ps", "A_PL": "pl", "A_LP": "lp", "A_FE": "fe", "A_CF": "bunch", "A_CM": "member"}
