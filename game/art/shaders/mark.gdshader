shader_type spatial;
// Old paint and what has run down (tools/art/paintwork.py): multiplies what lies below, so it takes that light, its grain, its cracks and its wheel marks.
// COLOR.rgb a quarter of the factor, COLOR.a how worn; UV the letters' atlas (10 more: cut as a stencil), -2..-1 a stripe, -0.75 what a wheel smeared, -3..-2 a run, -4.5 where water stood (-4.9: all the way down; -4.2: a dark edge, and what has dried below it), about -30 a blot; UV2 metres.
render_mode blend_mul, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D tex : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 f = COLOR.rgb * 4.0;
	float worn = COLOR.a;
	vec4 g = texture(grunge, UV2 * 0.37);
	vec4 d = texture(grunge, UV2 * 2.3 + 0.31);
	float k;
	if (UV.x < -20.0) {
		// lichen, moss, oil: islands with ragged edges, thinner outwards
		vec2 p = vec2(UV.x + 30.0, UV.y);
		float r = length(p);
		float n = g.g * 0.30 + d.g * 0.40 + texture(grunge, UV2 * 6.1 + 0.17).a * 0.30;
		k = smoothstep(0.0, 0.13, n - 0.30 - 0.42 * r * r - 0.22 * worn) * smoothstep(1.0, 0.75, r) * (1.0 - 0.5 * worn) * (0.8 + 0.4 * d.b);
	} else if (UV.x < -3.5) {
		// where water stood: an edge that wavers, darkest just below it, going out downwards in streaks
		float t = UV.y + (g.g - 0.5) * 0.20 + (d.a - 0.5) * 0.10;
		float s = texture(grunge, vec2(UV2.x * 0.8, UV2.y * 0.16)).b;
		float edge = 0.03 + fwidth(UV.y);
		bool dried = UV.x > -4.35, down = UV.x < -4.7 || dried;
		k = smoothstep(-edge, edge, t) * pow(clamp(1.0 - t, 0.0, 1.0), down ? 0.45 : 1.3) * mix(1.0, smoothstep(0.28, 0.72, s * 0.7 + g.r * 0.3 + 0.16), smoothstep(0.02, 0.5, t) * (down ? 0.45 : 1.0));
		f = dried ? mix(vec3(0.52, 0.50, 0.45), f, smoothstep(0.04, 0.26, t + (s - 0.5) * 0.16)) : f;
		k *= (1.0 - worn) * (0.72 + 0.56 * d.b);
	} else if (UV.x < -1.99) {
		// a run: streaks that begin together at the top and end one by one
		float across = -2.0 - UV.x;
		float s = texture(grunge, vec2(UV2.x * 0.9, UV2.y * 0.10)).b;
		float t = UV.y;
		float side = smoothstep(0.0, 0.28, min(across, 1.0 - across));
		k = smoothstep(0.10 + 0.75 * t, 0.42 + 0.75 * t, s * 0.75 + g.g * 0.25 + 0.16) * side * (1.0 - t * t) * smoothstep(0.0, 0.04, t + 0.02);
		k *= (1.0 - worn) * (0.75 + 0.5 * d.a);
	} else {
		float e;
		if (UV.x < -0.5 && UV.x > -1.0) {
			// what a wheel smears: soft at the edges, drawn out along its way and torn
			float s = texture(grunge, vec2(UV2.x * 0.45, UV2.y * 4.0)).b;
			float c = texture(grunge, vec2(UV2.x * 1.6, UV2.y * 1.6 + 0.4)).g;
			e = smoothstep(1.0, 0.15, abs(UV.y) + (s - 0.5) * 0.7) * smoothstep(0.34, 0.62, s * 0.55 + c * 0.30 + g.r * 0.15 + 0.06);
		} else if (UV.x < -0.5) {
			float v = abs(UV.y) + (UV.x + 2.0) * ((g.g - 0.5) * 0.10 + (d.a - 0.5) * 0.16);
			float w = max(fwidth(UV.y), 0.02);
			e = 1.0 - smoothstep(1.0 - w, 1.0 + w, v);
		} else {
			bool cut = UV.x > 5.0;
			vec2 u = vec2(UV.x - (cut ? 10.0 : 0.0), UV.y);
			vec4 a = texture(tex, u);
			float s = (cut ? a.g : a.r) + (d.a - 0.5) * 0.10;
			float w = clamp(fwidth(u.x) * 2048.0 * 0.036 + 0.012, 0.012, 0.45);
			e = smoothstep(0.5 - w, 0.5 + w, s);
		}
		// what feet, wheels, frost and fifty years have left of it
		float n = g.g * 0.42 + d.a * 0.30 + g.r * 0.28;
		float thin = smoothstep(worn * 0.62 + 0.02, worn * 0.62 + 0.24, n + 0.10);
		k = e * mix(UV.x > -0.5 ? 0.26 : 0.14, 1.0, thin) * (0.90 + 0.10 * g.b);
	}
	// where the surface shines it shines through paint too: only what it scatters is recoloured
	vec3 nw = normalize(wnrm);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	float nv = clamp(dot(nw, v), 0.02, 1.0), nl = dot(nw, sun_dir);
	float shine = 0.28 * pow(1.0 - nv, 5.0);
	if (nl > 0.0) {
		vec3 h = normalize(v + sun_dir);
		float nh = dot(nw, h), vh = dot(v, h);
		float q = nh * nh * (0.20 - 1.0) + 1.0;
		float spec = 0.20 / (3.1416 * q * q) * 0.5 / mix(2.0 * nl * nv, nl + nv, 0.45) * (0.008 + 0.34 * pow(1.0 - vh, 5.0));
		shine = max(shine, spec / (spec + 0.055));
	}
	ALBEDO = mix(vec3(1.0), f, k * (1.0 - clamp(shine, 0.0, 0.85)));
}
