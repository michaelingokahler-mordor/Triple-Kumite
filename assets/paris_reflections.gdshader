shader_type canvas_item;
render_mode unshaded;

// Red holds the cloud without the lattice; green is the fixed transmission of each pane.
uniform sampler2D glass_map : filter_linear, repeat_enable;

// Expanding, shallow wave crests inside the painted puddle.
vec3 ripple(vec2 position, float age) {
	float radius = length(position);
	float trail = age * 3.0 - radius;
	float crest = sin(trail * 30.0) * smoothstep(0.0, 0.045, trail)
			* (1.0 - smoothstep(0.05, 0.30, trail));
	crest *= smoothstep(0.0, 0.12, radius) * (1.0 - smoothstep(0.60, 1.0, radius));
	return vec3(position / max(radius, 0.001) * vec2(2.8, 1.4) * crest, 0.017 * crest);
}

void fragment() {
	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	vec4 color = texture(TEXTURE, UV);
	vec2 glass_uv = (pixel - vec2(176.0, 272.0)) / vec2(textureSize(glass_map, 0));
	if (all(greaterThanEqual(glass_uv, vec2(0.0))) && all(lessThan(glass_uv, vec2(1.0)))) {
		vec2 painted = texture(glass_map, glass_uv).rg;
		float travel = fract(TIME / 48.0);
		float moving = texture(glass_map, glass_uv - vec2(travel, 0.0)).r;
		// Replace the painted reflection while retaining glass detail and the metal frame.
		color.rgb += (moving - painted.r) * painted.g * vec3(0.388, 0.245, 0.064);
	} else if (pixel.x > 1270.0 && pixel.x < 1485.0 && pixel.y > 810.0 && pixel.y < 844.0) {
		float cycle = TIME / 8.0;
		vec3 wave = ripple((pixel - vec2(1347.0, 825.0)) / vec2(73.0, 11.0), fract(cycle))
				+ ripple((pixel - vec2(1439.0, 834.0)) / vec2(43.0, 6.0), fract(cycle - 0.34));
		if (wave.z != 0.0) {
			// Interpolate the existing reflected windows at subpixel displacements.
			vec2 sample_px = floor(pixel) + wave.xy;
			vec2 uv = (floor(sample_px) + 0.5) * TEXTURE_PIXEL_SIZE;
			vec2 f = fract(sample_px);
			vec3 upper = mix(texture(TEXTURE, uv).rgb, texture(TEXTURE, uv + vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).rgb, f.x);
			vec3 lower = mix(texture(TEXTURE, uv + vec2(0.0, TEXTURE_PIXEL_SIZE.y)).rgb,
					texture(TEXTURE, uv + TEXTURE_PIXEL_SIZE).rgb, f.x);
			color.rgb = mix(upper, lower, f.y) + vec3(wave.z);
		}
	}
	COLOR = color;
}
