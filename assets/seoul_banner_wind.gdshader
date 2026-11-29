shader_type canvas_item;
render_mode unshaded;

uniform float delay_seconds = 0.0;
const float MARGIN_PX = 9.0;
varying vec4 tint;

void vertex() {
	// Give the free hem room to swing outside the original sprite rectangle.
	VERTEX.x += (2.0 * UV.x - 1.0) * MARGIN_PX;
	tint = COLOR;
}

void fragment() {
	float phase = TAU * fract((TIME - delay_seconds) / 5.0);
	float height = UV.y;
	float freedom = smoothstep(0.07, 1.0, height);
	float sway = freedom * (6.0 * sin(phase - 1.5 * height)
			+ 1.5 * sin(2.0 * phase - 3.5 * height));

	vec2 cloth_uv = UV;
	cloth_uv.x += ((2.0 * UV.x - 1.0) * MARGIN_PX - sway) * TEXTURE_PIXEL_SIZE.x;
	cloth_uv.y += 0.02 * sway * sway * TEXTURE_PIXEL_SIZE.y;
	float edge = clamp(min(cloth_uv.x, 1.0 - cloth_uv.x) / TEXTURE_PIXEL_SIZE.x + 0.5, 0.0, 1.0);
	vec4 cloth = texture(TEXTURE, clamp(cloth_uv, 0.5 * TEXTURE_PIXEL_SIZE, 1.0 - 0.5 * TEXTURE_PIXEL_SIZE));
	COLOR = tint * vec4(cloth.rgb, cloth.a * edge);
}
