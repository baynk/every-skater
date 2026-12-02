shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Pigeons (game/src/art/pigeons.gd). UV.x -1..1 how far out on a wing, UV.y 1 its head. Instance custom: wings out, its own number, how hard it beats, 1 it walks.
#include "res://art/shaders/ambient.gdshaderinc"
varying vec3 wpos;
varying vec3 wnrm;
varying flat float own;
varying flat float flying;
varying vec3 part;                                     // how far out on a wing (0: none), from its front edge to its back one, or round and along the body

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	own = c.y;
	float out_ = c.x;
	float w = UV.x;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	if (abs(w) > 0.01) {
		float s = sign(w), a = abs(w);
		// laid along the body: a shell over its side from the shoulder back, the front edge below, the back edge on the back, the tips over the tail
		float f = UV2.x;
		float z = 0.055 - 0.232 * a - 0.030 * f * (1.0 - a);
		float zb = max(z, -0.095);
		float W = 0.0585 - 1.9 * (zb - 0.005) * (zb - 0.005) + 0.0045, H = 0.061 - 2.2 * (zb - 0.02) * (zb - 0.02) + 0.0045;
		float th = mix(mix(-0.42, 0.78, smoothstep(0.25, 1.0, a)), mix(0.85, 1.22, smoothstep(0.0, 0.35, a)), f);
		vec3 fold = vec3(s * W * cos(th), 0.1145 + H * sin(th), z);
		vec3 fold_n = normalize(vec3(s * cos(th) * H, sin(th) * W, 0.0));
		float t = TIME * 34.0 + c.y * 40.0;
		float ang = (sin(t - a * 0.9) * 0.95 * c.z + 0.18) * a;
		vec3 open = vec3(p.x * cos(ang * 0.8), p.y + a * 0.30 * sin(ang), p.z - 0.04 * a * cos(t) * c.z);
		p = mix(fold, open, out_);
		n = normalize(mix(fold_n, vec3(-s * sin(ang), cos(ang), 0.0), out_));
	}
	// on the ground: the head goes down to peck, or nods as it walks
	if (out_ < 0.5) {
		float beat = TIME * (1.3 + 0.5 * c.y) + c.y * 31.0;
		float peck = smoothstep(0.55, 0.85, sin(beat * 2.3)) * smoothstep(0.1, 0.5, sin(beat * 0.61)) * (1.0 - c.w);
		float tilt = peck * (0.22 + 0.95 * smoothstep(0.045, 0.115, p.z) * step(abs(w), 0.01));           // the body leans, the neck goes down
		vec3 q = p - vec3(0.0, 0.10, 0.0);
		p = vec3(q.x, q.y * cos(tilt) - q.z * sin(tilt), q.z * cos(tilt) + q.y * sin(tilt)) * vec3(1.0) + vec3(0.0, 0.10, 0.0);
		p = mix(VERTEX.y < 0.07 && abs(w) < 0.01 ? VERTEX : p, p, step(0.07, VERTEX.y));
		p.z += UV.y * c.w * 0.018 * sin(TIME * 16.0 + c.y * 9.0);
	} else if (VERTEX.y < 0.07) {
		p.y += 0.05;                                   // its feet drawn up
	}
	flying = out_;
	part = vec3(abs(w), UV2);
	VERTEX = p;
	NORMAL = n;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = (MODEL_MATRIX * vec4(n, 0.0)).xyz;
}

float grain(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

// feathers lie over one another like slates: lighter in the middle, a dark line where one ends (x across them, y along them, towards the tail); fades out where they are small
float slates(vec2 q) {
	float row = floor(q.y);
	q.x += 0.5 * mod(row, 2.0);
	vec2 f = vec2(fract(q.x) - 0.5, fract(q.y));
	float d = f.y + 1.7 * f.x * f.x;
	float w = max(fwidth(q.y), fwidth(q.x));
	float k = smoothstep(0.80 - 0.15 - w, 0.80, d) * (1.0 - smoothstep(0.98, 1.10 + w, d));
	return mix(1.0, 1.06 - 0.34 * k + 0.16 * (grain(vec2(floor(q.x), row)) - 0.5), 1.0 - smoothstep(0.35, 0.9, w));
}

void fragment() {
	vec3 n = normalize(wnrm);
	n = dot(n, CAMERA_POSITION_WORLD - wpos) < 0.0 ? -n : n;           // (wings and tail are thin: both sides are seen)
	// each has its own colour: most are grey, some brown, one white
	vec3 hers = (own > 0.93 ? vec3(4.5, 4.4, 4.2) : own > 0.72 ? vec3(1.15, 0.80, 0.60) : vec3(1.0)) * (0.8 + 0.5 * fract(own * 7.3));
	vec3 c = COLOR.rgb * hers;
	float white = own > 0.93 ? 0.4 : 1.0;
	if (part.x > 0.01 && flying < 0.5) {
		// the folded wing: pale grey, two bars across it, dark towards the tips; coverts small, quills long
		float a = part.x, f = part.y;
		float hue = own > 0.72 && own <= 0.93 ? 1.0 : 0.0;
		vec3 pale = mix(vec3(0.205, 0.213, 0.226), vec3(0.200, 0.150, 0.115), hue);
		vec3 bar = mix(vec3(0.022, 0.022, 0.026), vec3(0.060, 0.030, 0.018), hue);
		float g = fwidth(a) * 0.7 + 0.004;
		float o = a - 0.16 * (f - 0.5);
		float b1 = smoothstep(0.395 - g, 0.395 + g, o) * (1.0 - smoothstep(0.445 - g, 0.445 + g, o)) * smoothstep(0.12, 0.2, f);
		float b2 = smoothstep(0.535 - g, 0.535 + g, o) * (1.0 - smoothstep(0.60 - g, 0.60 + g, o)) * smoothstep(0.02, 0.1, f);
		c = own > 0.93 ? vec3(0.60) : mix(vec3(0.118, 0.112, 0.122) * hers, pale * (0.86 + 0.30 * fract(own * 7.3)), smoothstep(0.10, 0.27, a + 0.05 * sin(f * 9.0)));
		c = mix(c, bar, clamp(b1 + b2, 0.0, 1.0) * white);
		c = mix(c, bar * 1.6, smoothstep(0.66, 0.84, a) * 0.85 * white);
		c *= slates(a < 0.36 ? vec2(f * 6.0, a * 26.0) : vec2(f * 9.0, a * 9.0 + 0.6));
		c *= mix(0.62, 1.0, smoothstep(0.0, 0.07, f));                     // what lies under its front edge
	} else if (part.z < 5.0 && UV.y < 0.4) {
		c *= slates(vec2(part.y * 22.0, -part.z * 8.0));
	}
	// the neck shines green, and purple from the side
	float neck = smoothstep(0.36, 0.50, UV.y) * (1.0 - smoothstep(0.62, 0.95, UV.y)) * (own > 0.93 ? 0.0 : 1.0);
	vec3 nv = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float f = 1.0 - clamp(dot(nv, VIEW), 0.0, 1.0);
	c = mix(c, mix(vec3(0.042, 0.098, 0.076), vec3(0.092, 0.062, 0.104), smoothstep(0.35, 0.85, f)), neck * 0.6);
	c = mix(c, vec3(dot(c, vec3(0.3, 0.5, 0.2))), 0.30 * neck) * (1.0 - 0.10 * neck * grain(floor(part.yz * vec2(40.0, 30.0))));
	ALBEDO = min(c, vec3(0.7));
	ROUGHNESS = mix(0.82, 0.42, neck);
	SPECULAR = mix(0.2, 0.5, neck);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	IRRADIANCE = vec4(art_ambient(wpos + vec3(0.0, 0.2, 0.0), n), 1.0);
}
