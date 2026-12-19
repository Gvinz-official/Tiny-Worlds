shader_type canvas_item;
// Recolours foliage and grass by season (Season.Kind): spring blossoms,
// autumn gold and rust, winter snow on the sun-lit side. Green texels are
// found by colour, so roofs, wood, water and stone stay as drawn.

uniform int season = 1;          // 0 spring, 1 summer, 2 autumn, 3 winter
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float density = 2.0;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	bool green = c.a > 0.5 && c.g > c.r * 1.04 && c.g > c.b * 1.08;
	if (green && season != 1) {
		vec2 t = floor(world_pos * density);
		float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		vec3 col = c.rgb;
		if (season == 2) {
			float n = vnoise(t / 26.0);
			vec3 gold = vec3(lum * 1.40, lum * 1.12, lum * 0.48);
			vec3 rust = vec3(lum * 1.42, lum * 0.80, lum * 0.40);
			vec3 olive = vec3(lum * 1.18, lum * 1.10, lum * 0.55);
			vec3 warm = mix(gold, rust, smoothstep(0.6, 0.85, n) * smoothstep(0.55, 0.38, lum));
			col = mix(olive, warm, smoothstep(0.45, 0.75, n) * 0.85);
			col = mix(c.rgb, col, 0.8);
		} else if (season == 3) {
			float n = (vnoise(t / 9.0) - 0.5) * 0.1;
			float l = lum + n;
			if (l > 0.3) {
				col = mix(vec3(0.74, 0.80, 0.91), vec3(0.98, 0.99, 1.0), clamp((l - 0.3) * 2.4, 0.0, 1.0));
			} else {
				col = mix(c.rgb, vec3(0.42, 0.50, 0.56), 0.6);
			}
		} else if (season == 0) {
			col = c.rgb * vec3(1.04, 1.06, 0.96);
			float h = hash(t);
			if (h < 0.012) {
				col = vec3(0.98, 0.76, 0.78);
			} else if (h < 0.018) {
				col = vec3(1.0, 0.97, 0.9);
			}
		}
		c.rgb = mix(c.rgb, col, strength);
	}
	COLOR = c;
}
