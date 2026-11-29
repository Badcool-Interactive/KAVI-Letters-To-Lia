shader_type canvas_item;
// Still water in the valley: the sky's colour, gentle ripples and the moon's
// reflection as a shimmering column of light.
#include "res://shaders/story/common.gdshaderinc"

uniform float y_top = 760.0;
uniform float y_bot = 860.0;
uniform vec3 c_deep : source_color = vec3(0.06, 0.08, 0.18);
uniform vec3 c_sky : source_color = vec3(0.30, 0.26, 0.48);
uniform vec3 c_moon : source_color = vec3(1.0, 0.95, 0.82);
uniform vec2 moon = vec2(1180.0, 250.0);
uniform float extra_x = -9999.0;   // another light reflected (the travelling heart)
uniform vec3 c_extra : source_color = vec3(1.0, 0.5, 0.75);

void fragment() {
	vec2 w = world_at(SCREEN_UV);
	if (w.y < y_top || w.y > y_bot) discard;
	float t = (w.y - y_top) / (y_bot - y_top);
	vec3 col = mix(c_sky, c_deep, smoothstep(0.0, 1.0, t));
	float rip = vnoise(vec2(w.x * 0.03, w.y * 0.6 - TIME * 0.8));
	col += vec3(0.05, 0.06, 0.10) * (rip - 0.5);
	// the moon's column of light, broken into ripples
	float col_w = 26.0 + t * 40.0;
	float mx = exp(-pow((w.x - moon.x) / col_w, 2.0));
	float streak = smoothstep(0.45, 0.85, vnoise(vec2(w.x * 0.05, w.y * 0.9 + TIME * 1.2)));
	col += c_moon * mx * streak * 0.75;
	float ex = exp(-pow((w.x - extra_x) / 20.0, 2.0));
	col += c_extra * ex * streak * 0.8;
	float edge = smoothstep(0.0, 0.04, t) * smoothstep(1.0, 0.85, t);
	COLOR = vec4(col, edge);
}
