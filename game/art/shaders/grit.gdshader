shader_type spatial;
render_mode cull_disabled, specular_disabled, skip_vertex_transform;
// What comes off an edge where iron goes along it: sparks and grains, flown by fx.gd. Drawn solid (no blending) because only what is solid can tell the temporal
// upscaler where it was: they tell it they came from outside the picture, so that it shows them as they are instead of fading them away.
// Transform: x axis = speed, y axis = (half as wide as it is, 0 a grain or 1 a spark, length drawn per m/s), z axis = its colour, origin = place.
// Custom: the frame's stamp, age 0..1, seed, how bright.
#include "res://art/shaders/ambient.gdshaderinc"
uniform float stamp = 0.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
varying vec2 q;
varying flat vec4 col;
varying flat vec3 env;

void vertex() {
	float spark = MODEL_MATRIX[1].y;
	float age = INSTANCE_CUSTOM.y;
	vec3 p = MODEL_MATRIX[3].xyz;
	vec3 c = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec3 vv = mat3(VIEW_MATRIX) * MODEL_MATRIX[0].xyz;
	float sp = length(vv.xy);
	vec2 ax = sp > 0.05 ? vv.xy / sp : vec2(0.0, 1.0);
	// never thinner than a pixel
	float px = -c.z / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y * 0.5);
	float w = MODEL_MATRIX[1].x * (1.0 - 0.6 * age * spark);
	float ww = max(w, 0.62 * px);
	float len = ww + sp * MODEL_MATRIX[1].z * 0.5;
	float on = step(0.001, INSTANCE_CUSTOM.w) * step(age, 0.999);
	VERTEX = c + vec3(ax * VERTEX.y * 2.0 * len + vec2(ax.y, -ax.x) * VERTEX.x * 2.0 * ww, 0.0) * on;
	if (abs(INSTANCE_CUSTOM.x - stamp) > 0.5) {
		VERTEX.xy += vec2(8.0) * max(-c.z, 0.1);                     // the frame before, asked for where it was: not in the picture
	}
	NORMAL = mat3(VIEW_MATRIX) * normalize(vec3(0.0, 1.0, 0.0) + sun_dir * 0.6);
	q = UV * 2.0 - 1.0;
	float thin = clamp(w / ww, 0.25, 1.0);
	if (spark > 0.5) {
		// from yellow-white to a dull red
		vec3 hot = mix(vec3(1.0, 0.60, 0.22), vec3(1.0, 0.14, 0.02), smoothstep(0.05, 0.85, age));
		col = vec4(hot * INSTANCE_CUSTOM.w * mix(1.0, 0.12, smoothstep(0.25, 1.0, age)) * mix(0.45, 1.0, thin), 1.0);
		env = vec3(0.0);
	} else {
		col = vec4(MODEL_MATRIX[2].xyz * mix(0.7, 1.0, thin), 0.0);
		env = art_ambient(p, vec3(0.0, 1.0, 0.0));
	}
}

void fragment() {
	// a spark tapers to its tail, a grain is round
	float m = col.a > 0.5 ? abs(q.x) - (1.0 - 0.75 * abs(q.y)) : dot(q, q) - 1.0;
	if (m > 0.0) {
		discard;
	}
	if (col.a > 0.5) {
		ALBEDO = vec3(0.0);
		EMISSION = col.rgb;
	} else {
		ALBEDO = col.rgb;
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	IRRADIANCE = vec4(env, 1.0);
}
