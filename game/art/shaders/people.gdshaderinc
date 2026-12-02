uniform sampler2D bones : filter_nearest, repeat_disable, hint_default_transparent;
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bumps : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 neck_at;
uniform int neck = 0;
instance uniform vec4 clip = vec4(0.0, 1.0, 0.0, 0.0);          // its first row, how many, where it is now (in rows), it turns its head (radians)
instance uniform vec4 glad = vec4(0.0, 1.0, 0.0, 0.0);          // another clip: the same, and how much of it is seen
varying vec3 wpos;
varying vec3 wnrm;
varying vec3 wtan;
varying vec3 wbin;

void bone_rows(int b, int row, float w, inout vec4 r0, inout vec4 r1, inout vec4 r2) {
	r0 += texelFetch(bones, ivec2(b * 3, row), 0) * w;
	r1 += texelFetch(bones, ivec2(b * 3 + 1, row), 0) * w;
	r2 += texelFetch(bones, ivec2(b * 3 + 2, row), 0) * w;
}

void bone_at(int b, vec4 c, float w, bool loops, inout vec4 r0, inout vec4 r1, inout vec4 r2) {
	int n = int(c.y);
	float f = clamp(c.z, 0.0, c.y - 0.001);
	int i = min(int(f), n - 1);
	int j = i + 1 < n ? i + 1 : (loops ? 0 : i);
	float k = f - float(i);
	bone_rows(b, int(c.x) + i, w * (1.0 - k), r0, r1, r2);
	bone_rows(b, int(c.x) + j, w * k, r0, r1, r2);
}

void bone_all(int b, float w, inout vec4 r0, inout vec4 r1, inout vec4 r2) {
	bone_at(b, clip, w * (1.0 - glad.w), true, r0, r1, r2);
	if (glad.w > 0.0) {
		bone_at(b, glad, w * glad.w, false, r0, r1, r2);
	}
}

void vertex() {
	ivec4 b = ivec4(CUSTOM0 * 255.0 + 0.5);
	vec4 w = CUSTOM1 / max(dot(CUSTOM1, vec4(1.0)), 1e-4);
	vec4 r0 = vec4(0.0), r1 = vec4(0.0), r2 = vec4(0.0);
	bone_all(b.x, w.x, r0, r1, r2);
	if (w.y > 0.0) {
		bone_all(b.y, w.y, r0, r1, r2);
	}
	if (w.z > 0.0) {
		bone_all(b.z, w.z, r0, r1, r2);
	}
	if (w.w > 0.0) {
		bone_all(b.w, w.w, r0, r1, r2);
	}
	vec4 p = vec4(VERTEX, 1.0);
	vec3 q = vec3(dot(r0, p), dot(r1, p), dot(r2, p));
	vec3 n = vec3(dot(r0.xyz, NORMAL), dot(r1.xyz, NORMAL), dot(r2.xyz, NORMAL));
	vec3 t = vec3(dot(r0.xyz, TANGENT), dot(r1.xyz, TANGENT), dot(r2.xyz, TANGENT));
	vec3 bi = vec3(dot(r0.xyz, BINORMAL), dot(r1.xyz, BINORMAL), dot(r2.xyz, BINORMAL));
	float turn = clip.w * COLOR.r;
	if (abs(turn) > 0.001) {
		vec4 h0 = vec4(0.0), h1 = vec4(0.0), h2 = vec4(0.0);
		bone_all(neck, 1.0, h0, h1, h2);
		vec4 c = vec4(neck_at, 1.0);
		vec3 o = vec3(dot(h0, c), dot(h1, c), dot(h2, c));
		float s = sin(turn), k = cos(turn);
		q -= o;
		q = vec3(q.x * k + q.z * s, q.y, q.z * k - q.x * s) + o;
		n = vec3(n.x * k + n.z * s, n.y, n.z * k - n.x * s);
		t = vec3(t.x * k + t.z * s, t.y, t.z * k - t.x * s);
		bi = vec3(bi.x * k + bi.z * s, bi.y, bi.z * k - bi.x * s);
	}
	VERTEX = q;
	NORMAL = normalize(n);
	wpos = (MODEL_MATRIX * vec4(q, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
	wtan = normalize((MODEL_MATRIX * vec4(t, 0.0)).xyz);
	wbin = normalize((MODEL_MATRIX * vec4(bi, 0.0)).xyz);
}
