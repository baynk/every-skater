// What colour a tree has turned: most are gold, some are still green, some crimson, and their neighbours mostly like them. Where a tree stands says it, so
// that its model near by and its card far off are the same. A factor on the colours of the leaf sheets.
vec3 tree_turned(vec2 at) {
	float h = fract(sin(dot(floor(at) + vec2(1.0, 35.0), vec2(12.9898, 78.233))) * 43758.5453);
	float g = 0.5 + 0.25 * sin(at.x * 0.071 + 1.7 * sin(at.y * 0.043)) + 0.25 * sin(at.y * 0.083 + 1.3 * sin(at.x * 0.057) + 2.0);
	float t = 0.55 * h + 0.45 * g;
	vec3 c = mix(vec3(1.0), vec3(1.04, 0.80, 0.80), smoothstep(0.52, 0.60, t));
	c = mix(c, vec3(0.72, 0.17, 0.48), smoothstep(0.68, 0.74, t));
	return mix(c, vec3(0.40, 0.67, 0.64), smoothstep(0.31, 0.25, t));
}
