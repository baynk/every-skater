shader_type spatial;
// Stains, cracks, tar, oil: multiplies what lies below. tex: rgb the factor, a how much of it; COLOR.r strength.
render_mode blend_mul, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float gain = 1.0;
uniform float patchy = 0.6;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(tex, UV);
	float g = texture(grunge, (wpos.xy + wpos.zz) * vec2(0.17, 0.05)).g;
	float k = clamp(t.a * COLOR.r * gain * mix(1.0, smoothstep(0.2, 0.75, g) * 1.3, patchy), 0.0, 1.0);
	ALBEDO = mix(vec3(1.0), t.rgb, k);
}
