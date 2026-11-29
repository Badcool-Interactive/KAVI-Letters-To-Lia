shader_type canvas_item;
render_mode blend_add;
// A soft additive light (lantern, window, the heart): smooth falloff, no rings.
uniform vec3 c : source_color = vec3(1.0, 0.8, 0.5);
uniform float k = 1.0;
uniform float core = 0.12;

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = exp(-d * d * 4.5) * 0.55 + exp(-d * d / (core * core)) * 0.6;
	COLOR = vec4(c * a * k, 1.0);
}
