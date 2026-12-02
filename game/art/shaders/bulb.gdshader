shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
// The rectifier's bulb: thin clear glass, darker at its rim, silvered by mercury where it runs down inside (game/src/art/rectifier.gd)
uniform float level = 1.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float spot(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

void fragment() {
	float f = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float rim = f * f * f;
	// droplets in the dome
	vec2 q = vec2(atan(wpos.x - 28.86, wpos.z - 9.93) * 14.0, wpos.y * 60.0);
	float drop = step(0.93, spot(floor(q))) * smoothstep(0.5, 0.15, length(fract(q) - 0.5)) * smoothstep(1.42, 1.7, wpos.y);
	ALBEDO = mix(vec3(0.05, 0.055, 0.07), vec3(0.7), drop);
	METALLIC = drop * 0.9;
	ROUGHNESS = 0.06;
	SPECULAR = 0.6;
	EMISSION = vec3(0.30, 0.30, 0.85) * rim * 1.5 * level;
	ALPHA = clamp(0.05 + 0.50 * rim + 0.5 * drop, 0.0, 0.9);
	IRRADIANCE = vec4(vec3(0.02), 1.0);
}
