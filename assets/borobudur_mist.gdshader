shader_type canvas_item;
render_mode unshaded;

// The cropped mask follows the painted fog behind each ridge: red is far, green is near.
uniform sampler2D mist_mask : filter_nearest, repeat_disable;
const vec2 MASK_ORIGIN = vec2(944.0, 510.0);

float mist_drift(float along, float height) {
	// Bend and taper the wisps across the height of a bank as they drift to the right.
	float angle = along + 0.55 * sin(height);
	return 0.66 * sin(angle) + 0.24 * sin(2.0 * angle + height)
			+ 0.10 * sin(3.0 * angle - 0.7 * height);
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec2 local = UV / TEXTURE_PIXEL_SIZE - MASK_ORIGIN;
	vec2 mask_uv = local / vec2(textureSize(mist_mask, 0));
	if (all(greaterThanEqual(mask_uv, vec2(0.0))) && all(lessThan(mask_uv, vec2(1.0)))) {
		vec2 banks = texture(mist_mask, mask_uv).rg;
		float phase = TAU * fract(TIME / 24.0);
		float far_wisp = mist_drift(TAU * local.x / 264.0 - phase, local.y / 11.0);
		float near_wisp = mist_drift(TAU * local.x / 360.0 - phase + 1.7, local.y / 14.0);
		float density = banks.r * 0.080 * far_wisp + banks.g * 0.120 * near_wisp;
		base.rgb += density * vec3(1.0, 0.89, 0.84);
	}
	COLOR = base;
}
