shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled, fog_disabled;
// A wood tree's outline on a card that faces the sun: only to throw its shadow (tools/art/export.py: card)
uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap;

void fragment() {
	ALBEDO = vec3(0.1);
	ALPHA = texture(tex, UV).a;
	ALPHA_SCISSOR_THRESHOLD = 0.40;
}
