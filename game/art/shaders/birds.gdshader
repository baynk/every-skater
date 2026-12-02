shader_type spatial;
render_mode cull_disabled, world_vertex_coords, skip_vertex_transform, shadows_disabled;
// A loose flock going round high over the place. Instance custom: four random numbers. VERTEX.x wing span -1..1, z along the body.
uniform vec3 centre = vec3(0.0, 62.0, -30.0);
uniform vec2 radius = vec2(74.0, 48.0);
uniform float size = 0.62;
uniform float height = 11.0;
uniform vec3 col = vec3(0.016, 0.016, 0.018);
uniform float speed = 0.085;

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	float w = speed;
	float t = TIME * w + r.x * 0.55;
	vec2 rad = radius * (0.85 + 0.25 * r.y);
	vec3 p = centre + vec3(cos(t) * rad.x, (r.z - 0.5) * height + sin(TIME * 0.35 + r.w * 9.0) * 2.2, sin(t) * rad.y) + vec3(sin(TIME * 0.5 + r.y * 20.0), 0.0, cos(TIME * 0.43 + r.x * 20.0)) * 2.5;
	vec3 f = normalize(vec3(-sin(t) * rad.x, 0.0, cos(t) * rad.y));
	vec3 s = vec3(-f.z, 0.0, f.x);
	// beat, beat, glide
	float ph = TIME * (7.5 + 2.0 * r.w) + r.x * 50.0;
	float beat = sin(ph) * smoothstep(-0.2, 0.5, sin(TIME * 0.7 + r.y * 30.0));
	vec3 local = (VERTEX - MODEL_MATRIX[3].xyz);
	float wing = abs(local.x);
	vec3 up = normalize(vec3(0.0, 1.0, 0.0) + s * 0.25);
	vec3 v = s * local.x * (1.0 - 0.12 * abs(beat)) + up * (wing * wing * (0.15 + 0.75 * beat)) + f * local.z;
	vec3 wp = p + v * size;
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(up, 0.0)).xyz;
}

void fragment() {
	ALBEDO = col;
	ROUGHNESS = 0.7;
	IRRADIANCE = vec4(0.16, 0.17, 0.19, 1.0);
}
