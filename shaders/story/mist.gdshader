shader_type canvas_item;
// A drifting band of mist (fbm), brightest where the moon lights it.
#include "res://shaders/story/common.gdshaderinc"

uniform float y_c = 700.0;
uniform float thick = 90.0;
uniform vec3 c_mist : source_color = vec3(0.55, 0.58, 0.80);
uniform float k = 0.45;
uniform float speed = 0.012;
uniform vec2 moon = vec2(1180.0, 250.0);

void fragment() {
	vec2 w = world_at(SCREEN_UV);
	float band = exp(-pow((w.y - y_c) / thick, 2.0));
	float n = fbm(vec2(w.x * 0.0022 + TIME * speed, w.y * 0.008));
	float a = band * smoothstep(0.32, 0.85, n) * k;
	float lit = 0.6 + 0.4 * exp(-abs(w.x - moon.x) / 700.0);
	COLOR = vec4(c_mist * lit, a);
}
