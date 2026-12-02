// Nothing that grows may fill the picture: what comes near the lens is drawn grain by grain thinner and is gone before the lens touches it. The grain
// is another one every frame and the frames are added up in time, so what is seen is a fade, not a pattern. Shadows keep the whole plant.
// In fragment(), after ALPHA is set:  if (!IN_SHADOW_PASS && lens_off(VERTEX, FRAGCOORD.xy, TIME)) { ALPHA = 0.0; }      (only in shaders that cut out
// anyway: there it costs a dot product and a comparison for what is further off, and no fetch)
uniform vec2 lens = vec2(0.35, 1.10);        // metres from the lens: gone at x, whole from y on

bool lens_off(vec3 view, vec2 at, float t) {
	float d2 = dot(view, view);
	if (d2 > lens.y * lens.y) {
		return false;
	}
	float k = smoothstep(lens.x, lens.y, sqrt(d2));
	at += 5.588238 * mod(floor(t * 60.0), 64.0);
	return fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715)))) >= k;
}
