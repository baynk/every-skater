shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Detail that adding pictures up in time has softened, brought back: contrast-adaptive (what is already hard stays as it is), over the picture and under all
// that is written. amount 0..1 (ArtDirector.way; measured with tools/art/motion.py: so much that detail is nearest the truth and it flickers no more than that).
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform float amount = 0.5;
uniform float glare = 0.0;                     // 0..1: one has just come out of the dark (ArtDirector._dazzle)
uniform vec2 sun_at = vec2(0.5);

void fragment() {
	vec2 p = SCREEN_PIXEL_SIZE;
	vec3 e = textureLod(screen, SCREEN_UV, 0.0).rgb;
	vec3 b = textureLod(screen, SCREEN_UV - vec2(0.0, p.y), 0.0).rgb;
	vec3 d = textureLod(screen, SCREEN_UV - vec2(p.x, 0.0), 0.0).rgb;
	vec3 f = textureLod(screen, SCREEN_UV + vec2(p.x, 0.0), 0.0).rgb;
	vec3 h = textureLod(screen, SCREEN_UV + vec2(0.0, p.y), 0.0).rgb;
	float eb = e.g, lo = min(min(min(b.g, d.g), min(f.g, h.g)), eb), hi = max(max(max(b.g, d.g), max(f.g, h.g)), eb);
	float amp = sqrt(clamp(min(lo, 1.0 - hi) / max(hi, 1e-3), 0.0, 1.0));
	float w = -amp * amount / 5.0;
	vec3 c = clamp(((b + d + f + h) * w + e) / (1.0 + 4.0 * w), 0.0, 1.0);
	if (glare > 0.0) {
		vec2 q = (SCREEN_UV - sun_at) * vec2(p.y / p.x, 1.0);
		float r = length(q);
		// light that runs over, towards the sun, and what is bright already more than the rest
		float over = glare * (0.75 * exp(-r * r * 2.2) + 0.10);
		float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
		c = 1.0 - (1.0 - c) * (1.0 - clamp(over * (0.25 + 1.1 * lum), 0.0, 0.85) * vec3(1.0, 0.93, 0.80));
		// three rings of the lens on the line through the picture's middle
		for (int i = 0; i < 3; i++) {
			vec2 o = mix(sun_at, vec2(0.5), float(i) * 0.62 + 0.75);
			float k = length((SCREEN_UV - o) * vec2(p.y / p.x, 1.0)) / (0.035 + 0.03 * float(i));
			c += glare * 0.05 * smoothstep(1.0, 0.86, k) * (0.4 + 0.6 * smoothstep(0.5, 1.0, k)) * vec3(0.9, 0.75 - 0.1 * float(i), 0.45 + 0.1 * float(i));
		}
		c = min(c, vec3(1.0));
	}
	COLOR = vec4(c, 1.0);
}
