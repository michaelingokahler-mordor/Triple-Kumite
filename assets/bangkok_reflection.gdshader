shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec4 color = texture(TEXTURE, UV);
	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	// The temple lights are painted between the opposite bank and the wooden pier.
	float water = smoothstep(645.0, 659.0, pixel.y) * (1.0 - smoothstep(840.0, 851.0, pixel.y))
			* smoothstep(350.0, 390.0, pixel.x) * (1.0 - smoothstep(820.0, 860.0, pixel.x));
	if (water > 0.0) {
		float phase = TAU * fract(TIME / 6.0);
		float drift = 3.3 * sin(phase - pixel.y * 0.073)
				+ 1.4 * sin(2.0 * phase + pixel.y * 0.16 + pixel.x * 0.009);
		// Sample between columns so even a fraction of a pixel of drift stays smooth.
		float column = pixel.x - 0.5 - drift * water;
		vec2 uv_left = vec2((floor(column) + 0.5) * TEXTURE_PIXEL_SIZE.x, UV.y);
		vec4 shifted = mix(texture(TEXTURE, uv_left),
				texture(TEXTURE, uv_left + vec2(TEXTURE_PIXEL_SIZE.x, 0.0)), fract(column));
		// Include both ends of the moving glint so it vacates its original position.
		float gold = smoothstep(0.015, 0.085, max(color.r - color.b, shifted.r - shifted.b));
		color = mix(color, shifted, gold);
	}
	COLOR = color;
}
