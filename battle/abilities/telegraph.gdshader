// Ground indicator for a winding-up area attack: a circle, or a cone sector around local -Z.
// The inside fills up from the center as the wind-up progresses.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;

uniform vec4 color : source_color = vec4(1.0, 0.3, 0.2, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
// Total cone width in degrees; 360 = full circle.
uniform float angle_deg = 360.0;
// 1 = resolved: brief bright flash.
uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// PlaneMesh: UV (0,0) is the -X/-Z corner, so local -Z (forward) is p.y < 0.
	vec2 p = (UV - 0.5) * 2.0;
	float dist = length(p);
	if (dist > 1.0) {
		discard;
	}
	if (angle_deg < 360.0 && dist > 0.001) {
		float off_axis = degrees(abs(atan(p.x, -p.y)));
		if (off_axis > angle_deg * 0.5) {
			discard;
		}
	}
	float alpha = 0.18;
	if (dist <= progress) {
		alpha = 0.4;
	}
	if (dist > 0.93) {
		alpha = 0.85;
	}
	ALBEDO = mix(color.rgb, vec3(1.0), flash * 0.6);
	ALPHA = clamp(alpha + flash * 0.4, 0.0, 1.0);
}
