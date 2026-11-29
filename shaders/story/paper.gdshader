shader_type canvas_item;
// The page behind the graphic-novel panels: deep ink-blue paper with soft
// fibres and a gentle vignette.
uniform vec3 c : source_color = vec3(0.06, 0.06, 0.11);
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), u.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), u.x), u.y);
}
void fragment() {
	vec2 p = FRAGCOORD.xy;
	float fib = n(p * vec2(0.02, 0.35)) * 0.5 + n(p * 0.08) * 0.3 + n(p * 0.5) * 0.2;
	vec3 col = c * (0.9 + 0.2 * fib);
	vec2 d = SCREEN_UV - 0.5;
	col *= 1.0 - dot(d, d) * 0.9;
	COLOR = vec4(col, 1.0);
}
