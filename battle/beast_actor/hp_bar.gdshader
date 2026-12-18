// Thin billboarded HP bar: filled part in the team color, rest dark. Always drawn on top and
// kept at a constant on-screen size regardless of camera zoom.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled, blend_mix;

instance uniform float fill : hint_range(0.0, 1.0) = 1.0;
instance uniform vec4 fill_color : source_color = vec4(0.2, 0.8, 0.2, 1.0);
uniform vec4 back_color : source_color = vec4(0.05, 0.05, 0.05, 0.8);
// World size per meter of camera depth (with a 0.75 x 0.065 quad: ~57 x 5 px at FOV 50, 648 px).
uniform float scale_per_depth = 0.11;

void vertex() {
	float depth = max(-(VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).z, 0.1);
	float s = depth * scale_per_depth;
	// Face the camera at the node's position.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * s,
		INV_VIEW_MATRIX[1] * s,
		INV_VIEW_MATRIX[2] * s,
		MODEL_MATRIX[3]);
}

void fragment() {
	vec4 color = UV.x <= fill ? fill_color : back_color;
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
