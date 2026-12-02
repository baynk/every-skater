shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;
// The river: brown water with small waves, broken white below the weir. Where something went in, rings run out and white water drifts off.
#include "res://art/shaders/ambient.gdshaderinc"
uniform sampler2D waves : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grunge : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float weir_x = -75.0;
uniform vec3 deep = vec3(0.016, 0.020, 0.013);
uniform float strength = 0.16;
uniform vec4 hits[6];                  // where something went in: x, z, when, how hard
uniform int hit_n = 0;
uniform float now = 0.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME;
	float below = wpos.x - weir_x;
	float rough_water = below > 0.0 ? exp(-below / 26.0) : 0.0;
	vec2 f = vec2(0.45, 0.02) * t;
	vec2 a = texture(waves, (p - f) / 9.0).xy * 2.0 - 1.0;
	vec2 b = texture(waves, (p.yx * vec2(1.0, -1.0) + vec2(0.11, 0.35) * t) / 3.7).xy * 2.0 - 1.0;
	vec2 c = texture(waves, (p - f * 1.6) / 23.0 + 0.4).xy * 2.0 - 1.0;
	float calm = smoothstep(0.35, 0.65, texture(grunge, p * 0.011 - f * 0.004).g);
	float d = length(VERTEX);
	vec2 s = (a * 0.55 + b * 0.35 + c * 0.6) * strength * mix(0.35, 1.0, calm) * (1.0 + 2.2 * rough_water);
	s *= 1.0 / (1.0 + d * 0.006);
	float white = 0.0;
	if (hit_n > 0) {
		vec4 g0 = texture(grunge, p * 0.9 - f * 0.7);
		vec4 g1 = texture(grunge, p.yx * 2.7 - f.yx * 2.0 + 0.3);
		vec4 g2 = texture(grunge, p * 7.9 - f * 6.2 + 0.7);
		float torn = g0.g * 0.30 + g1.a * 0.36 + g2.a * 0.34;
		for (int i = 0; i < hit_n; i++) {
			float age = max(now - hits[i].z, 0.0);
			float hard = hits[i].w;
			vec2 q = p - hits[i].xy - vec2(0.36, 0.02) * age;       // it goes down with the stream
			float r = length(q);
			float u = r - 1.15 * age;
			float u2 = r - 0.62 * age - 0.1;
			float ring = sin(u * 8.0) * exp(-u * u * 1.5) * exp(-age * 0.50) + 0.7 * sin(u2 * 15.0) * exp(-u2 * u2 * 3.0) * exp(-age * 0.9);
			s += q / max(r, 0.08) * ring * hard * 0.75 / (1.0 + r * 0.7);
			float far = hard * (0.25 + 1.05 * (1.0 - exp(-age * 1.6)));
			float thin = age / (0.8 + 2.6 * hard);
			float w = smoothstep(far, far * 0.15, r + (g0.r - 0.5) * far * 0.9);
			white = max(white, w * smoothstep(0.43 + 0.40 * thin, 0.66 + 0.46 * thin, torn + 0.16 * w * (1.0 - thin)) * (1.0 - smoothstep(0.45, 1.0, thin)));
		}
	}
	vec3 n = normalize(vec3(-s.x, 1.0, -s.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(FRONT_FACING ? n : -n, 0.0)).xyz);
	// foam: streaks that thin out downstream. Where there is little of it it hangs together in strings round open water, as suds do
	float fo = 0.0;
	if (below > 0.0) {
		float g = texture(grunge, vec2((p.x - 1.1 * t) * 0.045, p.y * 0.14)).g;
		float h = texture(grunge, vec2((p.x - 0.7 * t) * 0.10, p.y * 0.24 + 0.3)).g;
		float much = smoothstep(0.62 - 0.42 * rough_water, 1.02 - 0.34 * rough_water, g * 0.6 + h * 0.5) * smoothstep(150.0, 4.0, below);
		fo = much;
		if (much > 0.002) {
			vec2 q = p - vec2(0.9, 0.03) * t;
			float u = abs(texture(waves, q / 2.3).x * 2.0 - 1.0);
			float v = abs(texture(waves, q.yx / 1.5 + 0.37).y * 2.0 - 1.0);
			float w = abs(texture(waves, q / 0.83 + 0.71).x * 2.0 - 1.0);
			float web = min(min(u * 1.0, v * 1.1), w * 1.5 + 0.06);
			float fine = fwidth(p.x) + fwidth(p.y);
			fo = mix(smoothstep(0.0, 0.10 + 0.5 * fine, much * 0.55 - web * (1.0 - much * 0.75)) * (0.35 + 0.65 * much), much * 0.5, smoothstep(0.25, 1.2, fine));
		}
	}
	fo = max(fo, white * 0.5);
	ALBEDO = mix(deep, vec3(0.62, 0.60, 0.55), fo * 0.85);
	ROUGHNESS = mix(0.05 + 0.10 * clamp(d / 160.0, 0.0, 1.0), 0.8, fo);
	SPECULAR = mix(0.28, 0.2, fo);
	IRRADIANCE = vec4(art_cube_at(vec3(0.0, 1.0, 0.0)), 1.0);
}
