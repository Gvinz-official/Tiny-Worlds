shader_type canvas_item;
// Replaces recolour-key pixels (R = 0.2 * tone, G = 0, B = 1) with the
// matching tone of `ramp`. Every other pixel passes through unchanged.
// Keys are defined in tools/art/palette.py (key_1..key_4).

uniform vec4 ramp[4] : source_color;

// In fragment(), COLOR already includes the texture colour, so keep the
// plain vertex/modulate colour separately.
varying vec4 modulate_color;

void vertex() {
	modulate_color = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a > 0.5 && c.g < 0.02 && c.b > 0.98) {
		int tone = clamp(int(round(c.r * 5.0)) - 1, 0, 3);
		c = vec4(ramp[tone].rgb, c.a);
	}
	COLOR = c * modulate_color;
}
