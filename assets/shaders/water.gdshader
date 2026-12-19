shader_type canvas_item;
// Animates the water in terrain chunk sprites (TerrainView). Water texels
// are found by colour: they are the only blue ones (bank soil, foam and paths
// are not). Everything stays on the texel grid, so it reads as pixel art:
// - slow drifting light ripples (thin bands that cross the deep water),
// - a gentle colour drift,
// - glints: small specks that twinkle, bright by day, faint at night.

uniform float glint_strength : hint_range(0.0, 1.0) = 1.0;
uniform vec3 glint_color : source_color = vec3(1.0, 0.976, 0.925);
uniform vec3 ripple_color : source_color = vec3(0.643, 0.886, 0.914);
// Texels per world unit (ArtScale.DENSITY).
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

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a > 0.5 && c.b - c.r > 0.15) {
		vec2 t = floor(world_pos * density);
		float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		bool open_water = lum < 0.62;   // not the light shore band
		// Ripples: thin wavy lines drifting down, broken into dashes.
		float line = sin(t.y * 0.42 + 2.2 * sin(t.x * 0.055 + TIME * 0.5) - TIME * 0.9);
		float dash = sin(t.x * 0.09 - t.y * 0.05 + TIME * 0.35) + 0.5 * sin(t.x * 0.23 + t.y * 0.11);
		if (open_water && line > 0.96 && dash > 0.55) {
			c.rgb = mix(c.rgb, ripple_color, 0.4);
		}
		// Colour drift.
		c.rgb *= 1.0 + 0.03 * sin(TIME * 0.35 + t.x * 0.015 + t.y * 0.02);
		// Glints: one candidate per 9x9 texel cell, about half of them used.
		vec2 cell = floor(t / 9.0);
		float h = hash(cell);
		vec2 spot = floor(vec2(hash(cell + 17.0), hash(cell + 41.0)) * 6.0) + 1.5;
		vec2 d = abs(t - cell * 9.0 + 0.5 - spot);
		float tw = pow(max(0.0, sin(TIME * (0.6 + h * 0.9) + h * 40.0)), 10.0) * step(0.5, h);
		float core = step(d.x + d.y, 0.6);
		float arm = step(d.x + d.y, 1.6) * step(min(d.x, d.y), 0.1);
		float g = max(core * tw, arm * step(0.55, tw) * 0.7) * glint_strength;
		if (open_water || core > 0.5) {
			c.rgb = mix(c.rgb, glint_color, step(0.18, g) * clamp(g * 1.4, 0.0, 0.95));
		}
	}
	COLOR = c;
}
