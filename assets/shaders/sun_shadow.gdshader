shader_type canvas_item;
render_mode unshaded;
// A flat silhouette of a sprite, used as its shadow on the ground.
uniform float strength : hint_range(0.0, 1.0) = 0.3;
uniform vec3 tint : source_color = vec3(0.13, 0.15, 0.27);

void fragment() {
	float a = texture(TEXTURE, UV).a;
	COLOR = vec4(tint, step(0.5, a) * strength);
}
