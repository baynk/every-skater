shader_type sky;
// Photographed sky with the sun moved to ours, and the horizon again at twice the resolution. The disc is drawn here.
uniform sampler2D pano : filter_linear, repeat_enable;
uniform sampler2D strip : filter_linear, repeat_enable;
uniform vec2 strip_range = vec2(-0.0698, 0.3229);      // elevations the strip covers, radians
uniform bool strip_on = false;
uniform float gain = 1.0;
uniform vec3 tint = vec3(1.0);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_col = vec3(1.0);
uniform float glare = 1.0;
uniform vec2 veil = vec2(0.66, 0.85);                  // what one sees of the sky (not what it lights) is held back round the sun, as by a graded glass before the lens: how much, how far (radians)
uniform vec2 knee = vec2(0.66, 1.25);                  // what is brighter than the first is bent over and never gets over the second
uniform float rich = 0.34;                             // and keeps its colour
uniform vec3 warm = vec3(1.06, 0.975, 0.93);           // the glass is a little warm

void sky() {
	vec3 d = EYEDIR;
	float el = asin(clamp(d.y, -1.0, 1.0));
	vec2 uv = vec2(fract(atan(d.x, -d.z) / TAU), 0.5 - el / PI);
	vec3 c = textureLod(pano, uv, 0.0).rgb;
	if (!AT_CUBEMAP_PASS) {
		if (strip_on) {
			float v = (strip_range.y - el) / (strip_range.y - strip_range.x);
			float k = smoothstep(0.0, 0.08, v) * smoothstep(1.0, 0.92, v);
			c = mix(c, textureLod(strip, vec2(uv.x, clamp(v, 0.002, 0.998)), 0.0).rgb, k);
		}
		c *= gain * tint;
		float a = acos(clamp(dot(d, sun_dir), -1.0, 1.0));
		float near = exp(-(a * a) / (veil.y * veil.y));
		c *= (1.0 - veil.x * near) * mix(vec3(1.0), warm, near);
		float y = dot(c, vec3(0.2126, 0.7152, 0.0722));
		float m = knee.y - knee.x;
		float y2 = y > knee.x ? knee.x + m * (1.0 - exp((knee.x - y) / m)) : y;
		c *= y2 / max(y, 1e-4);
		c = mix(vec3(y2), c, 1.0 + rich * smoothstep(0.35, 1.0, y2));
		float disc = smoothstep(0.0062, 0.0042, a);
		c += sun_col * (disc * 40.0 + glare * (1.4 * exp(-a * 34.0) + 0.16 * exp(-a * 7.0)));
	} else {
		c *= gain * tint;
	}
	COLOR = c;
}
