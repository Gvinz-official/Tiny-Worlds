shader_type canvas_item;
render_mode blend_add, unshaded;
// Soft slanted sunbeams drifting over the island at dawn and dusk.
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec3 ray_color : source_color = vec3(1.0, 0.85, 0.6);
uniform float slant = 0.45;

float hash(float n) { return fract(sin(n) * 43758.5453); }

float noise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), smoothstep(0.0, 1.0, f));
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float x = uv.x + uv.y * slant;
	float t = TIME * 0.015;
	float bands = noise(x * 7.0 + t * 3.0) * 0.6 + noise(x * 17.0 - t * 5.0) * 0.4;
	bands = smoothstep(0.45, 0.95, bands);
	// Strongest at the top of the screen, fading toward the bottom.
	float fall = mix(1.0, 0.25, uv.y);
	COLOR = vec4(ray_color * bands * fall * intensity * 0.22, 1.0);
}
