shader_type spatial;
// Wax, black and aluminium along edges that get ground: multiplies what lies below.
render_mode blend_mul, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float amount = 1.0;

void fragment() {
	float s = COLOR.r * amount;
	float v = UV.y;
	vec4 t = textureGrad(tex, vec2(UV.x / 2.4, v), dFdx(UV) * vec2(1.0 / 2.4, 1.0), dFdy(UV) * vec2(1.0 / 2.4, 1.0));
	vec4 g = texture(grunge, vec2(UV.x * 0.11 + COLOR.a, COLOR.g * 0.5 + 0.2));
	float patchy = smoothstep(0.05, 0.55, g.r * 0.45 + g.g * 0.5 + (s - 0.5) * 0.7);
	float wax = pow(t.r, 0.6) * patchy * clamp(s * 1.9, 0.0, 1.0);
	float fade = smoothstep(1.0, 0.6, v);
	vec3 m = mix(vec3(1.0), vec3(0.15, 0.14, 0.135), wax * fade);
	m *= 1.0 - 0.35 * t.g * clamp(s * 1.4, 0.0, 1.0) * fade;
	m = mix(m, vec3(1.35, 1.33, 1.30), t.b * clamp(s, 0.0, 1.0) * 0.55 * smoothstep(0.5, 0.1, v));
	if (COLOR.b > 0.5) {
		// painted steel: the paint is off along the edge and the metal bright, in lines; wax stands black beside it, rust starts where nobody has been for a while
		float bare = smoothstep(0.12, 0.62, s * (0.55 + 0.5 * g.g) + 0.25 * t.b - v * 0.75);
		vec3 metal = mix(vec3(2.6, 2.45, 2.3), vec3(5.2, 5.1, 4.95), smoothstep(0.2, 0.8, t.b * 0.6 + g.r * 0.5));
		vec3 off = mix(vec3(1.0), vec3(0.45, 0.43, 0.41), wax * fade * (1.0 - bare));
		off = mix(off, vec3(1.7, 0.95, 0.60), smoothstep(0.55, 0.80, g.b) * (1.0 - clamp(s * 1.2, 0.0, 1.0)) * 0.6 * fade);
		m = mix(off, metal, bare);
	}
	ALBEDO = m;
}
